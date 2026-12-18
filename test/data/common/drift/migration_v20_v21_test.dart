import "dart:io";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late Directory tempDir;
  late File dbFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp("takion_migration_v20");
    dbFile = File("${tempDir.path}/takion.db");
  });

  tearDown(() => tempDir.delete(recursive: true));

  test("changes Metron rejected for a missing ID are sent again", () async {
    const then = "2026-11-10T00:00:00.000Z";
    final seed = AppDatabase.forTesting(NativeDatabase(dbFile));

    Future<void> operation(
      String localId,
      String type,
      String operation, {
      String state = "blocked",
    }) => seed.outboxDao.upsert(
      OutboxOperationsCompanion.insert(
        id: "$localId-$operation",
        accountId: "local-user",
        entityType: type,
        entityLocalId: localId,
        operation: operation,
        payloadJson: "{}",
        coalesceKey: localId,
        state: Value(state),
        attemptCount: const Value(3),
        createdAt: DateTime.utc(2026, 11, 10),
        updatedAt: DateTime.utc(2026, 11, 10),
      ),
    );
    Future<void> item(int id, {required bool isRead}) =>
        seed.libraryItemDao.upsert(
          LibraryItemsCompanion.insert(
            id: "lib-$id",
            userId: "local-user",
            metronIssueId: id,
            metronSeriesId: 5,
            ownershipStatus: "owned",
            isRead: isRead,
            rating: const Value(4),
            metronCollectionId: Value(900 + id),
            format: "print",
            createdAt: then,
            updatedAt: then,
          ),
        );
    Future<void> subscription(int id, {required bool isActive}) =>
        seed.subscriptionDao.upsert(
          SeriesSubscriptionsCompanion.insert(
            id: "sub-$id",
            userId: "local-user",
            metronSeriesId: id,
            isActive: isActive,
            syncStatus: const Value("pending"),
            subscribedAt: then,
            createdAt: then,
            updatedAt: then,
          ),
        );

    await item(1, isRead: true);
    await item(2, isRead: false);
    await operation("scrobble-1", "scrobble", "scrobble");
    await operation("scrobble-2", "scrobble", "scrobble");
    await operation("lib-1", "collection", "patch");

    await seed.wishlistDao.upsert(
      WishlistItemsCompanion.insert(
        id: const Value(3),
        issueId: 3,
        seriesId: 5,
        seriesName: "Saga",
        issueNumber: "3",
        createdAt: then,
        updatedAt: then,
      ),
    );
    await operation("wish-3", "wishlist", "create");
    await operation("wish-4", "wishlist", "create");

    await subscription(5, isActive: true);
    await subscription(6, isActive: false);
    await operation("sub-5", "subscription", "create");
    await operation("sub-6", "subscription", "delete", state: "done");

    await seed.customStatement("PRAGMA user_version = 20");
    await seed.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
    final ready = await migrated.outboxDao.getReady(accountId: "local-user");

    expect(ready.map((op) => op.id).toSet(), {
      "scrobble-1-scrobble",
      "wish-3-create",
      "sub-5-create",
      "sub-6-delete",
    });
    expect(ready.every((op) => op.attemptCount == 0), isTrue);
    expect((await migrated.libraryItemDao.getByIssueId(1))!.rating, 4);
    await migrated.close();
  });
}
