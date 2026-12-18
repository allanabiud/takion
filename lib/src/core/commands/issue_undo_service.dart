import "package:drift/drift.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/data/common/drift/database.dart";

/// Everything stored about one issue's place in the library at one moment,
/// including the changes queued for Metron.
class IssueSnapshot {
  const IssueSnapshot({
    required this.issueId,
    required this.libraryItems,
    required this.wishlistItems,
    required this.readLogs,
    required this.activityEvents,
    required this.operations,
  });

  final int issueId;
  final List<LibraryItem> libraryItems;
  final List<WishlistItem> wishlistItems;
  final List<LibraryReadLog> readLogs;
  final List<ActivityEvent> activityEvents;
  final List<OutboxOperation> operations;

  LibraryItem? get _item =>
      libraryItems.where((item) => item.deletedAt == null).firstOrNull;

  /// Whether Metron has been told the issue was read. It has no way to take
  /// a read back.
  bool get isReadOnMetron =>
      (_item?.isRead ?? false) &&
      _item?.metronCollectionId != null &&
      !operations.any(
        (op) =>
            op.entityType == OutboxEntityType.scrobble &&
            OutboxState.unfinished.contains(op.state),
      );
}

/// Takes back edits to an issue exactly, as long as none has been sent.
///
/// Rebuilding the old state with new edits would lose details such as the
/// price and grade, and could not withdraw a read from Metron.
class IssueUndoService {
  IssueUndoService(this._db);

  /// How long edits wait before they are sent. Longer than Undo is offered.
  static const holdTime = Duration(seconds: 8);

  /// How long a new read waits, so its date can still be corrected. Metron
  /// cannot change or take back a read.
  static const readHoldTime = Duration(minutes: 1);

  final AppDatabase _db;

  Future<IssueSnapshot> capture(int issueId) {
    return _db.transaction(() async {
      final items = await (_db.select(
        _db.libraryItems,
      )..where((t) => t.metronIssueId.equals(issueId))).get();
      return IssueSnapshot(
        issueId: issueId,
        libraryItems: items,
        wishlistItems: await _db.wishlistDao.getByIssueIds([
          issueId,
        ], includeDeleted: true),
        readLogs: await _readLogs(issueId, items),
        activityEvents: await (_db.select(
          _db.activityEvents,
        )..where((t) => t.issueId.equals(issueId))).get(),
        operations: await _operations(issueId),
      );
    });
  }

  /// Keeps the issue's unsent changes on this device for a moment.
  Future<void> hold(int issueId, {Duration time = holdTime}) async {
    final until = DateTime.now().toUtc().add(time);
    for (final op in await _operations(issueId)) {
      if (!_isWaiting(op)) continue;
      if (op.notBefore?.isAfter(until) ?? false) continue;
      await (_db.update(_db.outboxOperations)..where((t) => t.id.equals(op.id)))
          .write(OutboxOperationsCompanion(notBefore: Value(until)));
    }
  }

  /// Puts [snapshot] back. Returns false, changing nothing, when an edit made
  /// since then has already been sent.
  Future<bool> restore(IssueSnapshot snapshot) {
    final issueId = snapshot.issueId;
    return _db.transaction(() async {
      final now = await capture(issueId);
      if (_wasSentSince(snapshot, now)) return false;

      await _deleteRows(now);

      final updatedAt = DateTime.now().toUtc().toIso8601String();
      for (final item in snapshot.libraryItems) {
        await _db
            .into(_db.libraryItems)
            .insert(item.copyWith(updatedAt: updatedAt));
      }
      for (final item in snapshot.wishlistItems) {
        await _db.into(_db.wishlistItems).insert(item);
      }
      for (final log in snapshot.readLogs) {
        await _db.into(_db.libraryReadLogs).insert(log);
      }
      for (final event in snapshot.activityEvents) {
        await _db.into(_db.activityEvents).insert(event);
      }
      for (final op in snapshot.operations) {
        await _db.into(_db.outboxOperations).insertOnConflictUpdate(op);
      }

      // Drive backup reads these to tell other devices what was deleted.
      final kept = _backupKeys(snapshot);
      for (final key in kept) {
        await _db.syncMetaDao.deleteByKey(key);
      }
      for (final key in _backupKeys(now).difference(kept)) {
        await _db.syncMetaDao.set(key, updatedAt);
      }
      return true;
    });
  }

  Future<void> _deleteRows(IssueSnapshot rows) async {
    final issueId = rows.issueId;
    await (_db.delete(
      _db.libraryItems,
    )..where((t) => t.metronIssueId.equals(issueId))).go();
    await _db.wishlistDao.deleteByIssueId(issueId);
    await (_db.delete(
      _db.libraryReadLogs,
    )..where((t) => t.id.isIn([for (final log in rows.readLogs) log.id]))).go();
    await (_db.delete(
      _db.activityEvents,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (_db.delete(
      _db.outboxOperations,
    )..where((t) => t.id.isIn([for (final op in rows.operations) op.id]))).go();
  }

  Set<String> _backupKeys(IssueSnapshot rows) => {
    for (final item in rows.libraryItems) "delete:library_items:${item.id}",
    for (final log in rows.readLogs) "delete:library_read_logs:${log.id}",
    for (final event in rows.activityEvents)
      "delete:activity_events:${event.id}",
  };

  bool _wasSentSince(IssueSnapshot before, IssueSnapshot now) {
    final statesBefore = {for (final op in before.operations) op.id: op.state};
    final statesNow = {for (final op in now.operations) op.id: op.state};
    return now.operations.any(
          (op) => !_isWaiting(op) && statesBefore[op.id] != op.state,
        ) ||
        before.operations.any(
          (op) =>
              op.state == OutboxState.running &&
              statesNow[op.id] != OutboxState.running,
        );
  }

  bool _isWaiting(OutboxOperation op) =>
      op.state == OutboxState.pending || op.state == OutboxState.retry;

  Future<List<OutboxOperation>> _operations(int issueId) =>
      (_db.select(_db.outboxOperations)..where(
            (t) =>
                t.coalesceKey.isIn([
                  "collection:lib-$issueId",
                  "wishlist:$issueId",
                ]) |
                t.entityLocalId.equals("scrobble-$issueId"),
          ))
          .get();

  Future<List<LibraryReadLog>> _readLogs(
    int issueId,
    List<LibraryItem> items,
  ) =>
      (_db.select(_db.libraryReadLogs)..where(
            (t) => t.collectionItemId.isIn({
              "lib-$issueId",
              for (final item in items) item.id,
            }),
          ))
          .get();
}
