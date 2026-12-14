import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class ReadingListDao extends DatabaseAccessor<AppDatabase> {
  ReadingListDao(super.db);

  Stream<List<ReadingList>> watchAll() {
    return (select(
      attachedDatabase.readingLists,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
  }

  Future<ReadingList?> getById(String id) async {
    return (select(
      attachedDatabase.readingLists,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<ReadingList?> getByMetronId({int? sourceId, int? arcId}) {
    final lists = attachedDatabase.readingLists;
    final query = select(lists)
      ..where(
        (t) => sourceId != null
            ? t.metronSourceId.equals(sourceId)
            : t.metronArcId.equalsNullable(arcId),
      )
      ..limit(1);
    return query.getSingleOrNull();
  }

  Future<List<ReadingListItem>> getItems(String listId) =>
      (select(attachedDatabase.readingListItems)
            ..where((t) => t.listId.equals(listId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

  Future<void> upsertList(ReadingListsCompanion entry) => transaction(() async {
    await into(attachedDatabase.readingLists).insertOnConflictUpdate(entry);
    await attachedDatabase.syncMetaDao.deleteByKey(
      "delete:reading_lists:${entry.id.value}",
    );
  });

  Future<void> setLastSyncedAt(String id, String time) =>
      (update(attachedDatabase.readingLists)..where((t) => t.id.equals(id)))
          .write(ReadingListsCompanion(lastSyncedAt: Value(time)));

  /// Makes [entries] the items of a list, and remembers the removed ones for
  /// the backup.
  Future<void> replaceItems(
    String listId,
    List<ReadingListItemsCompanion> entries,
  ) => transaction(() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final createdAt = {
      for (final row in await getItems(listId)) row.id: row.createdAt,
    };
    final kept = {for (final entry in entries) entry.id.value};
    await batch((batch) {
      batch.insertAllOnConflictUpdate(attachedDatabase.readingListItems, [
        for (final entry in entries)
          entry.copyWith(
            createdAt: Value(createdAt[entry.id.value] ?? now),
            updatedAt: Value(now),
          ),
      ]);
      // An item that was removed and put back must not be removed elsewhere.
      batch.deleteWhere(
        attachedDatabase.syncMeta,
        (t) => t.key.isIn([
          for (final id in kept)
            if (!createdAt.containsKey(id)) "delete:reading_list_items:$id",
        ]),
      );
      for (final id in createdAt.keys) {
        if (kept.contains(id)) continue;
        batch
          ..deleteWhere(
            attachedDatabase.readingListItems,
            (t) => t.id.equals(id),
          )
          ..insert(
            attachedDatabase.syncMeta,
            SyncMetaCompanion.insert(
              key: "delete:reading_list_items:$id",
              value: now,
            ),
            mode: InsertMode.insertOrReplace,
          );
      }
    });
  });

  Future<void> deleteById(String id) => transaction(() async {
    await replaceItems(id, const []);
    await (delete(
      attachedDatabase.readingLists,
    )..where((t) => t.id.equals(id))).go();
    await attachedDatabase.syncMetaDao.set(
      "delete:reading_lists:$id",
      DateTime.now().toUtc().toIso8601String(),
    );
  });
}
