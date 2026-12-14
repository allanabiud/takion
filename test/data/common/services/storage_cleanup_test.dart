import "package:drift/drift.dart" hide isNotNull, isNull;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/services/storage_cleanup.dart";

void main() {
  late AppDatabase db;
  final now = DateTime.utc(2026, 6, 15);
  final old = now.subtract(const Duration(days: 200));

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> storeAnswer(String key, DateTime time) =>
      db.remoteCacheDao.upsertEntry(
        accountId: "local-user",
        cacheKey: key,
        payloadJson: "{}",
        fetchedAt: time,
        staleAt: time,
        lastAccessedAt: time,
      );

  Future<void> storeList(String key, DateTime time) async {
    await db
        .into(db.pagedQueryCaches)
        .insert(
          PagedQueryCachesCompanion.insert(
            cacheKeyPrefix: "issues",
            pageKey: key,
            cachedAt: time.toIso8601String(),
          ),
        );
    await db
        .into(db.pagedQueryItems)
        .insert(
          PagedQueryItemsCompanion.insert(
            cacheKeyPrefix: "issues",
            pageKey: key,
            position: 0,
            entityId: 1,
          ),
        );
  }

  test("removes old answers but keeps those of the user's comics", () async {
    await db
        .into(db.libraryItems)
        .insert(
          LibraryItemsCompanion.insert(
            id: "lib-101",
            userId: "local-user",
            metronIssueId: 101,
            metronSeriesId: 201,
            ownershipStatus: "owned",
            isRead: false,
            format: "print",
            createdAt: old.toIso8601String(),
            updatedAt: old.toIso8601String(),
          ),
        );
    await storeAnswer("details:issue_details:101", old);
    await storeAnswer("details:series_details:201", old);
    await storeAnswer("details:issue_details:102", old);
    await storeAnswer("details:issue_details:103", now);
    await storeList("old", old);
    await storeList("new", now);

    await StorageCleanup(db).runIfDue(now: now);

    final answers = await db.select(db.remoteCacheEntries).get();
    expect(answers.map((entry) => entry.cacheKey).toSet(), {
      "details:issue_details:101",
      "details:series_details:201",
      "details:issue_details:103",
    });
    expect((await db.select(db.pagedQueryCaches).getSingle()).pageKey, "new");
    expect((await db.select(db.pagedQueryItems).getSingle()).pageKey, "new");
    expect(await db.select(db.libraryItems).get(), hasLength(1));
  });

  test("only forgets changes that were sent", () async {
    Future<void> queue(String id, String state) => db.outboxDao.upsert(
      OutboxOperationsCompanion.insert(
        id: id,
        accountId: "local-user",
        entityType: OutboxEntityType.collection,
        entityLocalId: "lib-$id",
        operation: OutboxOperationType.create,
        payloadJson: "{}",
        coalesceKey: "collection:lib-$id",
        state: Value(state),
        createdAt: old,
        updatedAt: old,
      ),
    );
    await queue("1", OutboxState.done);
    await queue("2", OutboxState.pending);
    await queue("3", OutboxState.blocked);

    await StorageCleanup(db).runIfDue(now: now);

    final left = await db.select(db.outboxOperations).get();
    expect(left.map((operation) => operation.id).toSet(), {"2", "3"});
  });

  test("runs once a day", () async {
    await StorageCleanup(db).runIfDue(now: now);
    await storeAnswer("details:issue_details:1", old);

    await StorageCleanup(db).runIfDue(now: now.add(const Duration(hours: 2)));
    expect(await db.select(db.remoteCacheEntries).get(), hasLength(1));

    await StorageCleanup(db).runIfDue(now: now.add(const Duration(hours: 25)));
    expect(await db.select(db.remoteCacheEntries).get(), isEmpty);
  });
}
