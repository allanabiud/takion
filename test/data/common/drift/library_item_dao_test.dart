import "package:drift/drift.dart";
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/drift/daos/library_item_dao.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/data/collection/analytics/collection_analytics_engine.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_model.dart";
import "package:takion/src/presentation/features/library/providers/collection_status_cache_provider.dart";

LibraryItemsCompanion _item({
  required int issueId,
  String ownershipStatus = "not_owned",
  bool isRead = false,
}) {
  final now = DateTime.now().toUtc().toIso8601String();
  return LibraryItemsCompanion(
    id: Value("lib-$issueId"),
    userId: const Value("local-user"),
    metronIssueId: Value(issueId),
    metronSeriesId: const Value(1),
    ownershipStatus: Value(ownershipStatus),
    isRead: Value(isRead),
    format: const Value("print"),
    createdAt: Value(now),
    updatedAt: Value(now),
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group("watchStatusRows", () {
    test(
      "emits initial rows and re-emits when a library item changes",
      () async {
        final emissions = <List<LibraryItemStatusRow>>[];
        final sub = db.libraryItemDao.watchStatusRows().listen(emissions.add);

        await db.libraryItemDao.batchUpsert([_item(issueId: 42)]);
        await db.libraryItemDao.batchUpsert([
          _item(issueId: 42, ownershipStatus: "owned", isRead: true),
        ]);

        await pumpEventQueue();
        await sub.cancel();

        expect(emissions, isNotEmpty);
        final latest = emissions.last;
        expect(latest, hasLength(1));
        expect(latest.first.metronIssueId, 42);
        expect(latest.first.ownershipStatus, "owned");
        expect(latest.first.isRead, isTrue);
      },
    );
  });

  group("collectionStatusCacheProvider", () {
    test("reflects library mutations without manual invalidation", () async {
      final container = ProviderContainer(
        overrides: [driftDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final statuses = <Map<int, IssueCollectionStatus>?>[];
      final sub = container.listen(collectionStatusCacheProvider, (_, next) {
        statuses.add(next.value);
      });

      await db.libraryItemDao.batchUpsert([_item(issueId: 7)]);

      final before = await container.read(collectionStatusCacheProvider.future);
      expect(before[7]?.isCollected, isFalse);

      await db.libraryItemDao.batchUpsert([
        _item(issueId: 7, ownershipStatus: "owned"),
      ]);

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        await pumpEventQueue();
        final current = container.read(collectionStatusCacheProvider).value;
        if (current?[7]?.isCollected == true) break;
      }

      final after = container.read(collectionStatusCacheProvider).value;
      expect(after?[7]?.isCollected, isTrue);

      final lastEmission = statuses.lastWhere((s) => s != null);
      expect(lastEmission?[7]?.isCollected, isTrue);

      sub.close();
    });
  });

  group("series summaries", () {
    test("include the name and cover of the series", () async {
      final now = DateTime.now().toUtc().toIso8601String();
      await db.metronEntityDao.upsertSeriesStubsBatch([
        MetronSeriesCompanion.insert(
          id: const Value(100),
          name: "Batman",
          volume: const Value(1),
          yearBegan: const Value(1940),
          issueCount: const Value(713),
          computedCoverUrl: const Value(
            "https://metron.cloud/media/batman.jpg",
          ),
        ),
      ]);

      await db.metronEntityDao.upsertIssueStubsBatch([
        MetronIssuesCompanion.insert(
          id: const Value(500),
          seriesId: const Value(100),
          number: "1",
          imageUrl: const Value("https://metron.cloud/media/issue1.jpg"),
        ),
      ]);

      await db.libraryItemDao.batchUpsert([
        LibraryItemsCompanion(
          id: const Value("lib-500"),
          userId: const Value("local-user"),
          metronIssueId: const Value(500),
          metronSeriesId: const Value(100),
          ownershipStatus: const Value("owned"),
          isRead: const Value(true),
          rating: const Value(5),
          format: const Value("print"),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      ]);

      final seriesSummaries = await db.libraryItemDao.getSeriesSummaries(
        Shelf.collected,
      );
      expect(seriesSummaries, hasLength(1));
      expect(seriesSummaries.first.seriesId, 100);
      expect(seriesSummaries.first.seriesName, "Batman");
      expect(
        seriesSummaries.first.computedCoverUrl,
        "https://metron.cloud/media/batman.jpg",
      );
    });

    test("count only the user's own comics, as the library does", () async {
      var id = 0;
      Future<void> add(String ownership, {bool isRead = false, int? rating}) =>
          db
              .into(db.libraryItems)
              .insert(
                LibraryItemsCompanion.insert(
                  id: "lib-${++id}",
                  userId: "local-user",
                  metronIssueId: id,
                  metronSeriesId: 100,
                  ownershipStatus: ownership,
                  isRead: isRead,
                  rating: Value(rating),
                  format: "print",
                  createdAt: "2026-01-01T00:00:00.000Z",
                  updatedAt: "2026-01-01T00:00:00.000Z",
                ),
              );
      await add("owned", isRead: true, rating: 4);
      await add("owned", isRead: true);
      await add("owned");
      await add("owned");
      await add("owned");
      // Read somewhere else, and marked unread again.
      await add("not_owned", isRead: true);
      await add("not_owned");

      Future<(int, int)> counts(Shelf shelf) async {
        final row = (await db.libraryItemDao.getSeriesSummaries(shelf)).single;
        return (row.categoryCount, row.libraryCount);
      }

      expect(await counts(Shelf.collected), (5, 5));
      expect(await counts(Shelf.read), (3, 6));
      expect(await counts(Shelf.unread), (3, 6));
      expect(await counts(Shelf.unrated), (2, 3));

      final stats = await CollectionAnalyticsEngine(
        db,
      ).watchCollectionStats().first;
      expect((stats.unreadCount, stats.unratedCount), (3, 2));
    });
  });
}
