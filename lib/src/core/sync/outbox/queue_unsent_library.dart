import "package:drift/drift.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/data/common/drift/database.dart";

/// Queues everything in the library that Metron has never heard of, such as
/// after restoring a backup from before the user connected an account.
///
/// Adding something that is already there changes nothing on Metron. Until it
/// is sent it counts as pending, or a sync would remove it as missing there.
///
/// Set [onlyComics] to leave out subscriptions and the wishlist.
Future<int> queueUnsentLibrary(
  AppDatabase db, {
  String accountId = "local-user",
  bool onlyComics = false,
}) => db.transaction(() async {
  final outbox = db.outboxDao;
  var queued = 0;

  Future<void> add({
    required String entityType,
    required String localId,
    required String coalesceKey,
    required Map<String, dynamic> payload,
  }) async {
    if (await outbox.hasUnfinishedForKey(
      accountId: accountId,
      coalesceKey: coalesceKey,
    )) {
      return;
    }
    await outbox.coalesceCreate(
      accountId: accountId,
      entityType: entityType,
      entityLocalId: localId,
      coalesceKey: coalesceKey,
      payload: payload,
    );
    queued++;
  }

  final items =
      await (db.select(db.libraryItems)..where(
            (t) =>
                t.ownershipStatus.equals("owned") &
                t.metronCollectionId.isNull() &
                t.deletedAt.isNull(),
          ))
          .get();
  for (final item in items) {
    await add(
      entityType: OutboxEntityType.collection,
      localId: item.id,
      coalesceKey: "collection:${item.id}",
      payload: {
        "issue": item.metronIssueId,
        "quantity": item.quantityOwned,
        "book_format": item.format.toUpperCase(),
        "grade": ?double.tryParse(item.conditionGrade ?? ""),
        "purchase_date": ?item.purchaseDate?.split("T").first,
        "purchase_price": ?item.pricePaid,
        "notes": ?item.notes,
        "rating": ?item.rating,
      },
    );
    await db.libraryItemDao.updateSyncStatus(
      item.id,
      ProjectionSyncState.pending,
    );
  }

  // After the comics themselves, as reading one adds it to the collection.
  // Without this, Metron would send them back as unread, and a sync would
  // remove those that were read but are not owned.
  final reads =
      await (db.select(db.libraryItems)..where(
            (t) =>
                t.isRead.equals(true) &
                t.ownershipStatus.isNotValue("wishlist") &
                t.metronCollectionId.isNull() &
                t.deletedAt.isNull(),
          ))
          .get();
  final logs = await db.readLogDao.getByItemIds([for (final r in reads) r.id]);
  final lastRead = <String, DateTime>{};
  for (final log in logs) {
    final readAt = DateTime.tryParse(log.readAt);
    final known = lastRead[log.collectionItemId];
    if (readAt != null && (known == null || readAt.isAfter(known))) {
      lastRead[log.collectionItemId] = readAt;
    }
  }
  for (final item in reads) {
    if (await outbox.hasUnfinishedForKey(
      accountId: accountId,
      coalesceKey: "scrobble:${item.metronIssueId}",
    )) {
      continue;
    }
    await outbox.coalesceScrobble(
      accountId: accountId,
      issueId: item.metronIssueId,
      rating: item.rating,
      dateRead:
          lastRead[item.id] ??
          DateTime.tryParse(item.firstReadAt ?? "") ??
          await undatedReadTimeFor(db, item.metronIssueId),
    );
    await db.libraryItemDao.updateSyncStatus(
      item.id,
      ProjectionSyncState.pending,
    );
    queued++;
  }

  if (onlyComics) return queued;

  final subscriptions =
      await (db.select(db.seriesSubscriptions)..where(
            (t) =>
                t.isActive.equals(true) &
                t.metronPullListId.isNull() &
                t.deletedAt.isNull(),
          ))
          .get();
  for (final subscription in subscriptions) {
    final seriesId = subscription.metronSeriesId;
    await add(
      entityType: OutboxEntityType.subscription,
      localId: "sub-$seriesId",
      coalesceKey: "subscription:$seriesId",
      payload: {"series": seriesId},
    );
    await (db.update(
      db.seriesSubscriptions,
    )..where((t) => t.id.equals(subscription.id))).write(
      const SeriesSubscriptionsCompanion(
        syncStatus: Value(ProjectionSyncState.pending),
      ),
    );
  }

  // One that was never sent has its issue ID, or a made up one, as its ID.
  final wishes =
      await (db.select(db.wishlistItems)..where(
            (t) =>
                (t.id.isSmallerThanValue(0) | t.id.equalsExp(t.issueId)) &
                t.deletedAt.isNull(),
          ))
          .get();
  for (final wish in wishes) {
    await add(
      entityType: OutboxEntityType.wishlist,
      localId: "wish-${wish.issueId}",
      coalesceKey: "wishlist:${wish.issueId}",
      payload: {
        "issue": wish.issueId,
        "priority": wish.priority,
        "desired_grade": ?wish.desiredGrade,
        "max_price": ?wish.maxPrice,
        "notes": ?wish.notes,
      },
    );
    await db.wishlistDao.updateSyncStatusByIssueId(
      wish.issueId,
      ProjectionSyncState.pending,
    );
  }
  return queued;
});
