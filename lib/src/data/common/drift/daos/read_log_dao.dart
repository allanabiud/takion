import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class ReadLogDao extends DatabaseAccessor<AppDatabase> {
  ReadLogDao(super.db);

  Stream<List<LibraryReadLog>> watchByIssueId(int metronIssueId) {
    final itemId = "lib-$metronIssueId";
    return (select(
      attachedDatabase.libraryReadLogs,
    )..where((t) => t.collectionItemId.equals(itemId))).watch();
  }

  Future<void> insert(LibraryReadLogsCompanion entry) async {
    await into(attachedDatabase.libraryReadLogs).insert(entry);
  }

  Future<void> batchInsert(List<LibraryReadLogsCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAll(attachedDatabase.libraryReadLogs, entries);
    });
  }

  Future<List<LibraryReadLog>> getByItemIds(Iterable<String> itemIds) =>
      (select(
        attachedDatabase.libraryReadLogs,
      )..where((t) => t.collectionItemId.isIn(itemIds))).get();

  /// Matches the sessions recorded by Metron to [remote], which holds all of
  /// them for each item. Those recorded on this device are kept, and stand in
  /// for a Metron one on the same day.
  Future<void> reconcileMetronReads(
    Map<String, List<({int id, String readAt})>> remote, {
    required String userId,
  }) async {
    if (remote.isEmpty) return;
    final existing = <String, List<LibraryReadLog>>{};
    for (final log in await getByItemIds(remote.keys)) {
      existing.putIfAbsent(log.collectionItemId, () => []).add(log);
    }
    final hasReads =
        existing.isNotEmpty || remote.values.any((reads) => reads.isNotEmpty);
    if (!hasReads) return;

    const deletedPrefix = "delete:library_read_logs:$_metronPrefix";
    final deletedHere = await attachedDatabase.syncMetaDao.getByPrefix(
      deletedPrefix,
    );
    final now = DateTime.now().toUtc().toIso8601String();
    final toInsert = <LibraryReadLogsCompanion>[];
    final toDelete = <String>[];

    for (final MapEntry(key: itemId, value: reads) in remote.entries) {
      final logs = existing[itemId] ?? const [];
      final remoteIds = {for (final read in reads) "$_metronPrefix${read.id}"};
      final knownIds = {for (final log in logs) log.id};
      final daysRecordedHere = {
        for (final log in logs)
          if (!log.id.startsWith(_metronPrefix)) _localDay(log.readAt),
      };

      toDelete.addAll(
        knownIds.where(
          (id) => id.startsWith(_metronPrefix) && !remoteIds.contains(id),
        ),
      );
      for (final read in reads) {
        final id = "$_metronPrefix${read.id}";
        final day = _localDay(read.readAt);
        if (day == null ||
            knownIds.contains(id) ||
            daysRecordedHere.contains(day) ||
            deletedHere.containsKey("delete:library_read_logs:$id")) {
          continue;
        }
        toInsert.add(
          LibraryReadLogsCompanion.insert(
            id: id,
            userId: userId,
            collectionItemId: itemId,
            readAt: read.readAt,
            createdAt: now,
          ),
        );
      }
    }

    if (toInsert.isEmpty && toDelete.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.libraryReadLogs, toInsert);
      b.deleteWhere(
        attachedDatabase.libraryReadLogs,
        (t) => t.id.isIn(toDelete),
      );
    });
  }

  static const _metronPrefix = "metron-";

  /// Not a "delete:" key, as those are removed after a month.
  static const _hiddenPrefix = "hidden_read:";

  static String _hiddenKey(String itemId, DateTime readAt) =>
      "$_hiddenPrefix$itemId:${readAt.millisecondsSinceEpoch ~/ 1000}";

  /// Leaves out a read on [readAt] when Metron sends it. Metron cannot change
  /// or remove a read, so one that was corrected here would come back.
  Future<void> hideMetronRead(String itemId, DateTime readAt) =>
      attachedDatabase.syncMetaDao.set(
        _hiddenKey(itemId, readAt),
        DateTime.now().toUtc().toIso8601String(),
      );

  Future<void> showMetronRead(String itemId, DateTime readAt) =>
      attachedDatabase.syncMetaDao.deleteByKey(_hiddenKey(itemId, readAt));

  /// Tells whether a read that Metron sent was corrected or removed here.
  Future<bool Function(String itemId, DateTime readAt)>
  hiddenMetronReads() async {
    final hidden = await attachedDatabase.syncMetaDao.getByPrefix(
      _hiddenPrefix,
    );
    return (itemId, readAt) => hidden.containsKey(_hiddenKey(itemId, readAt));
  }

  static DateTime? _localDay(String readAt) {
    final local = DateTime.tryParse(readAt)?.toLocal();
    return local == null ? null : DateTime(local.year, local.month, local.day);
  }

  Future<void> batchDeleteByItemIds(List<String> collectionItemIds) async {
    if (collectionItemIds.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final logs = await (select(
      attachedDatabase.libraryReadLogs,
    )..where((t) => t.collectionItemId.isIn(collectionItemIds))).get();

    await batch((b) {
      for (final itemId in collectionItemIds) {
        b.deleteWhere(
          attachedDatabase.libraryReadLogs,
          (t) => t.collectionItemId.equals(itemId),
        );
      }
      for (final log in logs) {
        b.insertAllOnConflictUpdate(attachedDatabase.syncMeta, [
          SyncMetaCompanion.insert(
            key: "delete:library_read_logs:${log.id}",
            value: now,
          ),
        ]);
      }
    });
  }

  Future<void> deleteById(String id) async {
    await transaction(() async {
      await (delete(
        attachedDatabase.libraryReadLogs,
      )..where((t) => t.id.equals(id))).go();
      await attachedDatabase.syncMetaDao.set(
        "delete:library_read_logs:$id",
        DateTime.now().toUtc().toIso8601String(),
      );
    });
  }
}
