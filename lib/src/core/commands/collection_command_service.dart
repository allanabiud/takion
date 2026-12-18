import "dart:convert";

import "package:drift/drift.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/data/common/drift/database.dart" as db;
import "package:takion/src/domain/collection/entities/library_item.dart";
import "package:takion/src/domain/common/undated_read.dart";

/// Service that executes collection mutations atomically against the local database
/// and records an intent in the durable outbox within the same Drift transaction.
class CollectionCommandService {
  CollectionCommandService(
    this._database, {
    this.defaultAccountId = "local-user",
  });

  final db.AppDatabase _database;
  final String defaultAccountId;

  String idForIssue(int issueId) => "lib-$issueId";
  String readLogId(int issueId) =>
      "read-$issueId-${DateTime.now().microsecondsSinceEpoch}";

  /// Optimistically adds or updates an issue in the collection.
  Future<db.LibraryItem> addToCollection({
    required int issueId,
    required int seriesId,
    String? accountId,
    LibraryOwnershipStatus ownershipStatus = LibraryOwnershipStatus.owned,
    bool isRead = false,
    int? rating,
    DateTime? purchaseDate,
    double? pricePaid,
    int quantityOwned = 1,
    LibraryItemFormat format = LibraryItemFormat.print,
    DateTime? firstReadAt,
    String? conditionGrade,
    DateTime? acquiredOn,
    String? notes,
  }) async {
    final effectiveAccount = accountId ?? defaultAccountId;
    final now = DateTime.now().toUtc();
    final nowIso = now.toIso8601String();
    final localId = idForIssue(issueId);
    final sanitizedRating = (rating != null && rating > 0) ? rating : null;

    final formatRaw = switch (format) {
      LibraryItemFormat.digital => "digital",
      LibraryItemFormat.both => "both",
      LibraryItemFormat.print => "print",
    };

    return _database.transaction(() async {
      final existing = await _database.libraryItemDao.getById(localId);

      // Mutual exclusivity: if added to collection, delete from wishlist
      final wishItem = await _database.wishlistDao.getByIssueId(issueId);
      if (wishItem != null) {
        await _database.wishlistDao.deleteByIssueId(issueId);
        await _database.outboxDao.coalesceDelete(
          accountId: effectiveAccount,
          entityType: OutboxEntityType.wishlist,
          entityLocalId: "wish-$issueId",
          // An unsent wishlist item still uses its issue ID as its row ID.
          entityRemoteId: wishItem.id == issueId ? null : wishItem.id,
          coalesceKey: "wishlist:$issueId",
        );
      }

      final companion = db.LibraryItemsCompanion(
        id: Value(localId),
        userId: Value(effectiveAccount),
        metronIssueId: Value(issueId),
        metronSeriesId: Value(seriesId),
        ownershipStatus: const Value("owned"),
        isRead: Value(isRead),
        metronCollectionId: Value(existing?.metronCollectionId),
        syncStatus: const Value(ProjectionSyncState.pending),
        rating: Value(sanitizedRating),
        purchaseDate: Value(
          purchaseDate?.toIso8601String() ?? existing?.purchaseDate,
        ),
        pricePaid: Value(pricePaid ?? existing?.pricePaid),
        quantityOwned: Value(quantityOwned),
        format: Value(formatRaw),
        firstReadAt: Value(
          !isRead
              ? null
              : firstReadAt?.toIso8601String() ??
                    ((existing?.isRead ?? false)
                        ? existing?.firstReadAt
                        : null),
        ),
        conditionGrade: Value(conditionGrade ?? existing?.conditionGrade),
        acquiredOn: Value(
          acquiredOn?.toIso8601String() ??
              purchaseDate?.toIso8601String() ??
              existing?.acquiredOn ??
              nowIso,
        ),
        notes: Value(notes ?? existing?.notes),
        remoteModified: Value(existing?.remoteModified),
        deletedAt: const Value(null),
        createdAt: Value(existing?.createdAt ?? nowIso),
        updatedAt: Value(nowIso),
      );

      await _database.libraryItemDao.upsert(companion);

      final payload = <String, dynamic>{
        "issue": issueId,
        "quantity": quantityOwned,
        "book_format": formatRaw.toUpperCase(),
        "grade": ?(conditionGrade != null
            ? double.tryParse(conditionGrade)
            : null),
        "purchase_date": ?purchaseDate?.toIso8601String().split("T").first,
        "purchase_price": ?pricePaid,
        "notes": ?notes,
        "is_read": isRead,
        "rating": ?sanitizedRating,
      };

      if (!isRead) {
        await _database.outboxDao.cancelScrobble(
          accountId: effectiveAccount,
          issueId: issueId,
        );
      }

      if (existing?.metronCollectionId != null) {
        await _queueItemUpdate(
          accountId: effectiveAccount,
          existing: existing!,
          rating: sanitizedRating,
          payload: payload,
        );
      } else {
        await _database.outboxDao.coalesceCreate(
          accountId: effectiveAccount,
          entityType: OutboxEntityType.collection,
          entityLocalId: localId,
          coalesceKey: "collection:$localId",
          payload: payload,
          baseRemoteModified: existing?.remoteModified,
        );
      }

      return _database.libraryItemDao.requireById(localId);
    });
  }

  /// Queues an edit to an item Metron already has. Ratings are the only field
  /// Metron accepts edits to, so anything else stays on this device.
  Future<void> _queueItemUpdate({
    required String accountId,
    required db.LibraryItem existing,
    required int? rating,
    required Map<String, dynamic> payload,
  }) async {
    final outbox = _database.outboxDao;
    final coalesceKey = "collection:${existing.id}";

    // Added back before the removal was sent, so Metron never needs to know.
    final queued = await outbox.getActiveByCoalesceKey(
      accountId: accountId,
      coalesceKey: coalesceKey,
    );
    if (queued?.operation == OutboxOperationType.delete) {
      await outbox.deleteById(queued!.id);
    }

    final inFlight = await outbox.getRunningByCoalesceKey(
      accountId: accountId,
      coalesceKey: coalesceKey,
    );
    final beingDeleted = inFlight?.operation == OutboxOperationType.delete;

    if (existing.rating != rating || beingDeleted) {
      await outbox.coalescePatch(
        accountId: accountId,
        entityType: OutboxEntityType.collection,
        entityLocalId: existing.id,
        entityRemoteId: existing.metronCollectionId,
        coalesceKey: coalesceKey,
        payload: {...payload, "rating": rating},
        baseRemoteModified: existing.remoteModified,
      );
    }

    await _database.libraryItemDao.updateSyncStatus(
      existing.id,
      await outbox.hasUnfinishedForIssue(existing.metronIssueId)
          ? ProjectionSyncState.pending
          : ProjectionSyncState.synced,
    );
  }

  /// Optimistically removes an issue from the collection.
  Future<void> removeFromCollection({
    required int issueId,
    String? accountId,
  }) async {
    final effectiveAccount = accountId ?? defaultAccountId;
    final localId = idForIssue(issueId);

    await _database.transaction(() async {
      final existing = await _database.libraryItemDao.getById(localId);
      if (existing == null) return;

      await _database.outboxDao.cancelScrobble(
        accountId: effectiveAccount,
        issueId: issueId,
      );

      if (existing.metronCollectionId == null) {
        // Created locally and never synced remotely: delete directly and cancel outbox
        await _database.libraryItemDao.deleteById(localId);
        await _database.outboxDao.coalesceDelete(
          accountId: effectiveAccount,
          entityType: OutboxEntityType.collection,
          entityLocalId: localId,
          coalesceKey: "collection:$localId",
        );
      } else {
        // Exists on remote: mark soft deleted locally and queue remote delete
        await _database.libraryItemDao.applyOptimisticDelete(localId);
        await _database.outboxDao.coalesceDelete(
          accountId: effectiveAccount,
          entityType: OutboxEntityType.collection,
          entityLocalId: localId,
          entityRemoteId: existing.metronCollectionId,
          coalesceKey: "collection:$localId",
          baseRemoteModified: existing.remoteModified,
        );
      }
    });
  }

  /// Queues a read on an unknown date for an item already stored as read.
  Future<void> scrobbleUndated({
    required int issueId,
    int? rating,
    String? accountId,
  }) => _database.transaction(() async {
    await _database.outboxDao.coalesceScrobble(
      accountId: accountId ?? defaultAccountId,
      issueId: issueId,
      rating: rating,
      dateRead: await undatedReadTimeFor(_database, issueId),
    );
    await _database.libraryItemDao.updateSyncStatus(
      idForIssue(issueId),
      ProjectionSyncState.pending,
    );
  });

  /// Moves a read to the date [to], or to an unknown date if that is null.
  /// [logId] is the session to move, or null when the read has none. If other
  /// sessions remain, moving one to an unknown date removes it.
  ///
  /// Returns whether Metron was already sent the old date, which it keeps.
  Future<bool> changeReadDate({
    required int issueId,
    required String? logId,
    required DateTime? to,
    String? accountId,
  }) {
    final effectiveAccount = accountId ?? defaultAccountId;
    final outbox = _database.outboxDao;
    final readLogs = _database.readLogDao;

    return _database.transaction(() async {
      final item = await _database.libraryItemDao.getByIssueId(issueId);
      if (item == null) return false;

      final logs = await readLogs.getByItemIds([item.id]);
      final old = logs.where((log) => log.id == logId).firstOrNull;
      final oldDate = old != null
          ? DateTime.tryParse(old.readAt)
          : logs.isEmpty
          ? DateTime.tryParse(item.firstReadAt ?? "")
          : null;
      if (old != null) await readLogs.deleteById(old.id);
      if (oldDate != null) await readLogs.hideMetronRead(item.id, oldDate);

      final now = DateTime.now().toUtc();
      if (to != null) {
        await readLogs.showMetronRead(item.id, to);
        await _database.libraryItemDao.insertReadLog(
          db.LibraryReadLogsCompanion(
            id: Value(readLogId(issueId)),
            userId: Value(effectiveAccount),
            collectionItemId: Value(item.id),
            readAt: Value(to.toUtc().toIso8601String()),
            notes: Value(old?.notes),
            createdAt: Value(now.toIso8601String()),
          ),
        );
      }

      final dates = [
        for (final log in logs)
          if (log.id != old?.id) ?DateTime.tryParse(log.readAt),
        ?to,
      ]..sort();
      await (_database.update(
        _database.libraryItems,
      )..where((t) => t.id.equals(item.id))).write(
        db.LibraryItemsCompanion(
          isRead: const Value(true),
          firstReadAt: Value(dates.firstOrNull?.toUtc().toIso8601String()),
          updatedAt: Value(now.toIso8601String()),
        ),
      );

      var wasSent = oldDate != null;
      db.OutboxOperation? unsent;
      for (final op in await outbox.getActiveScrobbles(
        accountId: effectiveAccount,
        issueId: issueId,
      )) {
        final date = DateTime.tryParse(
          (jsonDecode(op.payloadJson) as Map)["date_read"] as String? ?? "",
        );
        if (date == null) continue;
        if (oldDate == null
            ? isUndatedRead(date)
            : date.isAtSameMomentAs(oldDate)) {
          unsent = op;
          wasSent = false;
        }
      }

      if (unsent != null && to == null && dates.isNotEmpty) {
        await outbox.deleteById(unsent.id);
      } else if (unsent != null) {
        final date = to ?? await undatedReadTimeFor(_database, issueId);
        await (_database.update(
          _database.outboxOperations,
        )..where((t) => t.id.equals(unsent!.id))).write(
          db.OutboxOperationsCompanion(
            payloadJson: Value(
              jsonEncode({
                ...jsonDecode(unsent.payloadJson) as Map<String, dynamic>,
                "date_read": date.toUtc().toIso8601String(),
              }),
            ),
            updatedAt: Value(now),
          ),
        );
      } else if (to != null) {
        await outbox.coalesceScrobble(
          accountId: effectiveAccount,
          issueId: issueId,
          dateRead: to,
          isAnother: true,
        );
      }
      await _database.libraryItemDao.updateSyncStatus(
        item.id,
        await outbox.hasUnfinishedForIssue(issueId)
            ? ProjectionSyncState.pending
            : ProjectionSyncState.synced,
      );
      return wasSent;
    });
  }

  /// Optimistically records a reading session and enqueues a scrobble.
  Future<db.LibraryReadLog> scrobble({
    required int issueId,
    required DateTime dateRead,
    int? rating,
    String? notes,
    String? accountId,
    bool isAnother = false,
  }) async {
    final effectiveAccount = accountId ?? defaultAccountId;
    final localId = idForIssue(issueId);
    final now = DateTime.now().toUtc();
    final logId = readLogId(issueId);
    final sanitizedRating = (rating != null && rating > 0) ? rating : null;

    return _database.transaction(() async {
      final existing = await _database.libraryItemDao.getById(localId);
      if (existing != null) {
        await _database.libraryItemDao.applyOptimisticPatch(
          localId,
          isRead: const Value(true),
          rating: sanitizedRating != null ? Value(sanitizedRating) : null,
          syncStatus: const Value(ProjectionSyncState.pending),
        );
      }

      final log = db.LibraryReadLogsCompanion(
        id: Value(logId),
        userId: Value(effectiveAccount),
        collectionItemId: Value(existing?.id ?? localId),
        readAt: Value(dateRead.toIso8601String()),
        notes: Value(notes),
        createdAt: Value(now.toIso8601String()),
      );

      await _database.libraryItemDao.insertReadLog(log);

      await _database.outboxDao.coalesceScrobble(
        accountId: effectiveAccount,
        issueId: issueId,
        rating: sanitizedRating,
        dateRead: dateRead,
        isAnother: isAnother,
      );

      return db.LibraryReadLog(
        id: logId,
        userId: effectiveAccount,
        collectionItemId: existing?.id ?? localId,
        readAt: dateRead.toIso8601String(),
        notes: notes,
        createdAt: now.toIso8601String(),
      );
    });
  }
}

/// What Metron is sent as the date of a read on an unknown date.
Future<DateTime> undatedReadTimeFor(
  db.AppDatabase database,
  int issueId,
) async {
  final issue = await database.metronEntityDao.getIssue(issueId);
  return undatedReadTime(
    DateTime.tryParse(issue?.storeDate ?? "") ??
        DateTime.tryParse(issue?.coverDate ?? ""),
  );
}
