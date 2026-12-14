import "package:drift/drift.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/sync/outbox/outbox_action_result.dart";
import "package:takion/src/data/common/drift/database.dart";

class OutboxProjectionApplier {
  const OutboxProjectionApplier(this._db);

  final AppDatabase _db;

  Future<void> applyCanonicalWriteResult(
    OutboxOperation op,
    OutboxActionResult result,
  ) async {
    final now = DateTime.now().toUtc().toIso8601String();

    switch (op.entityType) {
      case OutboxEntityType.collection:
        await _applyCollectionResult(op, result, now);
        break;
      case OutboxEntityType.scrobble:
        await _applyScrobbleResult(op, result, now);
        break;
      case OutboxEntityType.pullSeries:
        await _applyPullSeriesResult(op, result, now);
        break;
      case OutboxEntityType.wishlist:
        await _applyWishlistResult(op, result, now);
        break;
    }
  }

  /// A row only counts as synced once nothing else is queued for it, or the
  /// next pull would overwrite the change that is still waiting.
  Future<String> _libraryStatus(int issueId) async =>
      await _db.outboxDao.hasUnfinishedForIssue(issueId)
      ? ProjectionSyncState.pending
      : ProjectionSyncState.synced;

  Future<void> _applyCollectionResult(
    OutboxOperation op,
    OutboxActionResult result,
    String now,
  ) async {
    final issueId = metronIdFromLocalId(op.entityLocalId);
    final status = issueId == null
        ? ProjectionSyncState.synced
        : await _libraryStatus(issueId);

    if (op.operation == OutboxOperationType.delete) {
      await (_db.delete(_db.libraryItems)..where(
            (t) => t.id.equals(op.entityLocalId) & t.deletedAt.isNotNull(),
          ))
          .go();
      // Still here: the user added it back while the delete was in flight.
      await (_db.update(
        _db.libraryItems,
      )..where((t) => t.id.equals(op.entityLocalId))).write(
        LibraryItemsCompanion(
          metronCollectionId: const Value(null),
          remoteModified: const Value(null),
          syncStatus: Value(status),
        ),
      );
      return;
    }

    await (_db.update(
      _db.libraryItems,
    )..where((t) => t.id.equals(op.entityLocalId))).write(
      LibraryItemsCompanion(
        syncStatus: Value(status),
        metronCollectionId: Value.absentIfNull(result.remoteId),
        remoteModified: Value.absentIfNull(result.remoteModified),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> _applyScrobbleResult(
    OutboxOperation op,
    OutboxActionResult result,
    String now,
  ) async {
    final issueId = metronIdFromLocalId(op.entityLocalId);
    if (issueId == null) return;

    await (_db.update(
      _db.libraryItems,
    )..where((t) => t.metronIssueId.equals(issueId))).write(
      LibraryItemsCompanion(
        syncStatus: Value(await _libraryStatus(issueId)),
        metronCollectionId: Value.absentIfNull(result.remoteId),
        remoteModified: Value.absentIfNull(result.remoteModified),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> _applyPullSeriesResult(
    OutboxOperation op,
    OutboxActionResult result,
    String now,
  ) async {
    final seriesId = metronIdFromLocalId(op.entityLocalId);

    if (seriesId == null) return;

    // A newer change is queued; it decides the final state.
    final superseded = await _db.outboxDao.hasUnfinishedForKey(
      accountId: op.accountId,
      coalesceKey: op.coalesceKey,
    );
    final isDelete = op.operation == OutboxOperationType.delete;

    await (_db.update(
      _db.seriesSubscriptions,
    )..where((t) => t.metronSeriesId.equals(seriesId))).write(
      SeriesSubscriptionsCompanion(
        metronPullListId: isDelete
            ? const Value(null)
            : Value.absentIfNull(result.remoteId),
        isActive: superseded ? const Value.absent() : Value(!isDelete),
        syncStatus: superseded
            ? const Value.absent()
            : const Value(ProjectionSyncState.synced),
        deletedAt: superseded
            ? const Value.absent()
            : Value(isDelete ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> _applyWishlistResult(
    OutboxOperation op,
    OutboxActionResult result,
    String now,
  ) async {
    if (op.operation == OutboxOperationType.delete ||
        op.operation == OutboxOperationType.acquire) {
      final remoteId = op.entityRemoteId;
      if (remoteId != null) {
        await (_db.delete(
          _db.wishlistItems,
        )..where((t) => t.id.equals(remoteId) & t.deletedAt.isNotNull())).go();
      }
      return;
    }

    final issueId = metronIdFromLocalId(op.entityLocalId);
    if (issueId == null || result.remoteId == null) return;

    final superseded = await _db.outboxDao.hasUnfinishedForKey(
      accountId: op.accountId,
      coalesceKey: op.coalesceKey,
    );
    await (_db.update(
      _db.wishlistItems,
    )..where((t) => t.issueId.equals(issueId))).write(
      WishlistItemsCompanion(
        id: Value(result.remoteId!),
        syncStatus: superseded
            ? const Value.absent()
            : const Value(ProjectionSyncState.synced),
        updatedAt: Value(now),
      ),
    );
  }
}
