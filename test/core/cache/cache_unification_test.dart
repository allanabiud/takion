import "package:drift/drift.dart" hide isNull, isNotNull;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/cache/cache_pinning_service.dart";
import "package:takion/src/data/catalog/datasources/local/paged_local_cache.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;
  late CachePinningService pinningService;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    pinningService = CachePinningService(db);
  });

  tearDown(() async {
    await db.close();
  });

  group("RemoteCacheDao & CachePinningService", () {
    test("upsert, get, touch, and pin operations work properly", () async {
      final now = DateTime.now().toUtc();
      await db.remoteCacheDao.upsertEntry(
        accountId: "local-user",
        cacheKey: "test:key:1",
        etag: '"123"',
        payloadJson: '{"test": 1}',
        fetchedAt: now,
        staleAt: now.add(const Duration(hours: 1)),
      );

      final entry = await db.remoteCacheDao.getEntry(
        "local-user",
        "test:key:1",
      );
      expect(entry, isNotNull);
      expect(entry!.etag, '"123"');
      expect(entry.payloadJson, '{"test": 1}');
      expect(entry.isPinned, isFalse);

      await db.remoteCacheDao.setPinned("local-user", "test:key:1", true);
      final pinnedEntry = await db.remoteCacheDao.getEntry(
        "local-user",
        "test:key:1",
      );
      expect(pinnedEntry!.isPinned, isTrue);
    });

    test(
      "LRU eviction respects maxEntries and never evicts pinned items",
      () async {
        final now = DateTime.now().toUtc();

        // Insert 5 entries with different lastAccessedAt
        for (var i = 1; i <= 5; i++) {
          await db.remoteCacheDao.upsertEntry(
            accountId: "local-user",
            cacheKey: "key:$i",
            payloadJson: '{"i": $i}',
            fetchedAt: now,
            staleAt: now.add(const Duration(days: 1)),
            lastAccessedAt: now.add(Duration(minutes: i)),
            isPinned: i == 1, // key:1 is pinned!
          );
        }

        // Evict to maxEntries: 2 (unpinned count is 4, so 2 excess unpinned)
        final evicted = await db.remoteCacheDao.evictLru(
          accountId: "local-user",
          maxEntries: 2,
        );
        expect(evicted, 2);

        // key:1 must survive because it's pinned
        expect(await db.remoteCacheDao.get("local-user", "key:1"), isNotNull);
        // Oldest unpinned (key:2 and key:3) should be evicted
        expect(await db.remoteCacheDao.get("local-user", "key:2"), isNull);
        expect(await db.remoteCacheDao.get("local-user", "key:3"), isNull);
        // Newest unpinned (key:4 and key:5) should survive
        expect(await db.remoteCacheDao.get("local-user", "key:4"), isNotNull);
        expect(await db.remoteCacheDao.get("local-user", "key:5"), isNotNull);
      },
    );

    test(
      "pinEssentialEntities pins library items, subscriptions, wishlist",
      () async {
        // Seed user data
        final nowStr = DateTime.now().toUtc().toIso8601String();
        await db
            .into(db.libraryItems)
            .insert(
              LibraryItemsCompanion.insert(
                id: "lib-1",
                userId: "local-user",
                metronIssueId: 101,
                metronSeriesId: 201,
                ownershipStatus: "owned",
                isRead: false,
                format: "print",
                createdAt: nowStr,
                updatedAt: nowStr,
              ),
            );

        await db
            .into(db.seriesSubscriptions)
            .insert(
              SeriesSubscriptionsCompanion.insert(
                id: "sub-1",
                userId: "local-user",
                metronSeriesId: 202,
                subscribedAt: nowStr,
                isActive: true,
                createdAt: nowStr,
                updatedAt: nowStr,
              ),
            );

        await db
            .into(db.wishlistItems)
            .insert(
              WishlistItemsCompanion.insert(
                id: const Value(1),
                issueId: 102,
                seriesId: 203,
                seriesName: "Batman",
                issueNumber: "1",
                createdAt: nowStr,
                updatedAt: nowStr,
              ),
            );

        // Create unpinned cache entries for these items
        final now = DateTime.now().toUtc();
        for (final key in [
          "details:issue_details:101",
          "details:series_details:201",
          "details:series_details:202",
          "details:issue_details:102",
          "details:series_details:203",
          "unrelated:key",
        ]) {
          await db.remoteCacheDao.upsertEntry(
            accountId: "local-user",
            cacheKey: key,
            payloadJson: "{}",
            fetchedAt: now,
            staleAt: now.add(const Duration(days: 1)),
            isPinned: false,
          );
        }

        await pinningService.pinEssentialEntities(accountId: "local-user");

        // Verify essential keys are now pinned
        expect(
          (await db.remoteCacheDao.get(
            "local-user",
            "details:issue_details:101",
          ))!.isPinned,
          isTrue,
        );
        expect(
          (await db.remoteCacheDao.get(
            "local-user",
            "details:series_details:202",
          ))!.isPinned,
          isTrue,
        );
        expect(
          (await db.remoteCacheDao.get(
            "local-user",
            "details:issue_details:102",
          ))!.isPinned,
          isTrue,
        );
        // Unrelated key is still unpinned
        expect(
          (await db.remoteCacheDao.get(
            "local-user",
            "unrelated:key",
          ))!.isPinned,
          isFalse,
        );
      },
    );
  });

  test("details are stored as Metron sent them", () async {
    final cache = DetailsLocalCache(db, "issue_details");
    expect(await cache.read(456), isNull);
    expect(await cache.cachedAt(456), isNull);

    await cache.store(456, {"id": 456, "number": "1"});

    expect(await cache.read(456), {"id": 456, "number": "1"});
    expect(await cache.cachedAt(456), isNotNull);
  });
}
