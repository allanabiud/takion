import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_event_names.dart";
import "package:takion/src/presentation/features/issues/providers/issue_series_resolver.dart";
import "package:takion/src/presentation/providers/providers.dart";

class IssueMyDetailsData {
  const IssueMyDetailsData({required this.item, required this.readLogs});

  final LibraryItem? item;
  final List<LibraryReadLog> readLogs;
}

final issueMyDetailsProvider = FutureProvider.autoDispose
    .family<IssueMyDetailsData, int>((ref, issueId) async {
      final libraryRepository = ref.read(libraryRepositoryProvider);
      final item = await libraryRepository.getItemByIssueId(issueId);
      final logs = await libraryRepository.getReadLogsByIssueId(issueId);
      return IssueMyDetailsData(item: item, readLogs: logs);
    });

final issueMyDetailsControllerProvider = NotifierProvider.autoDispose
    .family<IssueMyDetailsController, AsyncValue<void>, int>(
      IssueMyDetailsController.new,
    );

class IssueMyDetailsController extends Notifier<AsyncValue<void>> {
  IssueMyDetailsController(this._issueId);

  final int _issueId;

  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<void> saveDetails({
    required bool isCollected,
    required bool isRead,
    required int? rating,
    required DateTime? purchaseDate,
    required double? pricePaid,
    required int quantityOwned,
    required LibraryItemFormat format,
    required String? conditionGrade,
    required String? notes,
  }) async {
    final keepAlive = ref.keepAlive();
    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      try {
        final libraryRepository = ref.read(libraryRepositoryProvider);
        final activityRepository = ref.read(activityRepositoryProvider);
        final db = ref.read(driftDatabaseProvider);

        final existing = await libraryRepository.getItemByIssueId(_issueId);
        final seriesId = await resolveIssueSeriesId(
          ref,
          _issueId,
          existingSeriesId: existing?.metronSeriesId,
        );

        if (seriesId == null || seriesId <= 0) {
          throw StateError(
            "Could not save this issue because its series metadata is unavailable. "
            "Try refreshing the issue details, then save again.",
          );
        }

        final wasCollected =
            existing?.ownershipStatus == LibraryOwnershipStatus.owned;
        final wasRead = existing?.isRead ?? false;

        final now = DateTime.now().toUtc();
        final (seriesId: _, :seriesName, :issueNumber, :imageUrl) =
            await storedIssueNames(db, _issueId);

        await db.transaction(() async {
          Future<void> recordEvents() async {
            if (isCollected && !wasCollected) {
              await activityRepository.addEvent(
                LibraryActivityEvent(
                  id: "act-col-$_issueId-${now.microsecondsSinceEpoch}",
                  userId: "local-user",
                  type: ActivityEventType.collected,
                  issueId: _issueId,
                  seriesId: seriesId,
                  seriesName: seriesName,
                  issueNumber: issueNumber,
                  imageUrl: imageUrl,
                  timestamp: now,
                ),
              );
            } else if (!isCollected && wasCollected) {
              await activityRepository.deleteEventsByIssueIds([
                _issueId,
              ], type: ActivityEventType.collected);
            }

            if (isRead && !wasRead) {
              await activityRepository.addEvent(
                LibraryActivityEvent(
                  id: "act-read-$_issueId-${now.microsecondsSinceEpoch}",
                  userId: "local-user",
                  type: ActivityEventType.read,
                  issueId: _issueId,
                  seriesId: seriesId,
                  seriesName: seriesName,
                  issueNumber: issueNumber,
                  imageUrl: imageUrl,
                  timestamp: now,
                ),
              );
            } else if (!isRead && wasRead) {
              await activityRepository.deleteEventsByIssueIds([
                _issueId,
              ], type: ActivityEventType.read);
            }
          }

          if (!isCollected && !isRead) {
            if (existing != null) {
              await libraryRepository.deleteItemByIssueId(_issueId);
            }
            await recordEvents();
          } else {
            final resolvedRating = isRead
                ? ((rating != null && rating > 0) ? rating : null)
                : null;
            final firstReadAt = isRead ? (existing?.firstReadAt ?? now) : null;

            if (isCollected) {
              await ref
                  .read(wishlistRepositoryProvider)
                  .removeFromWishListByIssueId(_issueId);
            }

            await libraryRepository.upsertItem(
              metronIssueId: _issueId,
              metronSeriesId: seriesId,
              ownershipStatus: isCollected
                  ? LibraryOwnershipStatus.owned
                  : LibraryOwnershipStatus.notOwned,
              isRead: isRead,
              rating: resolvedRating,
              purchaseDate: purchaseDate,
              pricePaid: pricePaid,
              quantityOwned: quantityOwned,
              format: format,
              firstReadAt: firstReadAt,
              conditionGrade: conditionGrade,
              notes: notes,
              acquiredOn: existing?.acquiredOn ?? now,
            );

            if (isRead && !wasRead) {
              await libraryRepository.addReadLog(
                metronIssueId: _issueId,
                readAt: now,
              );
            }

            await recordEvents();
          }
        });

        ref.invalidate(issueMyDetailsProvider(_issueId));
      } finally {
        keepAlive.close();
      }
    });
  }

  Future<void> addReadLogAt(DateTime readAt) async {
    final keepAlive = ref.keepAlive();
    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      try {
        final libraryRepository = ref.read(libraryRepositoryProvider);
        final activityRepository = ref.read(activityRepositoryProvider);
        final db = ref.read(driftDatabaseProvider);

        final item = await libraryRepository.getItemByIssueId(_issueId);
        if (item == null) {
          throw StateError(
            "Add the issue to your library before logging reads.",
          );
        }

        final normalizedReadAt = readAt.toUtc();

        final (seriesId: _, :seriesName, :issueNumber, :imageUrl) =
            await storedIssueNames(db, _issueId);

        await db.transaction(() async {
          await libraryRepository.upsertItem(
            metronIssueId: item.metronIssueId,
            metronSeriesId: item.metronSeriesId,
            ownershipStatus: item.ownershipStatus,
            isRead: true,
            rating: item.rating,
            purchaseDate: item.purchaseDate,
            pricePaid: item.pricePaid,
            quantityOwned: item.quantityOwned,
            format: item.format,
            firstReadAt: item.firstReadAt?.isBefore(normalizedReadAt) ?? false
                ? item.firstReadAt
                : normalizedReadAt,
            conditionGrade: item.conditionGrade,
            notes: item.notes,
            acquiredOn: item.acquiredOn,
          );

          await libraryRepository.addReadLog(
            metronIssueId: _issueId,
            readAt: normalizedReadAt,
            isAnother: true,
          );

          await activityRepository.addEvent(
            LibraryActivityEvent(
              id: "act-read-$_issueId-${normalizedReadAt.microsecondsSinceEpoch}",
              userId: "local-user",
              type: ActivityEventType.read,
              issueId: _issueId,
              seriesId: item.metronSeriesId,
              seriesName: seriesName,
              issueNumber: issueNumber,
              imageUrl: imageUrl,
              timestamp: normalizedReadAt,
            ),
          );
          await _holdReads();
        });

        ref.invalidate(issueMyDetailsProvider(_issueId));
      } finally {
        keepAlive.close();
      }
    });
  }

  /// Moves a read to the date [to], or to an unknown date if that is null.
  /// Returns whether Metron was already sent the old date, which it keeps.
  Future<bool> changeReadDate({
    required String? readLogId,
    required DateTime? to,
  }) async {
    final keepAlive = ref.keepAlive();
    state = const AsyncValue.loading();
    var wasSent = false;

    state = await AsyncValue.guard(() async {
      try {
        final activityRepository = ref.read(activityRepositoryProvider);
        final libraryRepository = ref.read(libraryRepositoryProvider);
        final db = ref.read(driftDatabaseProvider);
        final (:seriesId, :seriesName, :issueNumber, :imageUrl) =
            await storedIssueNames(db, _issueId);

        await db.transaction(() async {
          wasSent = await libraryRepository.changeReadDate(
            metronIssueId: _issueId,
            readLogId: readLogId,
            to: to,
          );
          final logs = await libraryRepository.getReadLogsByIssueId(_issueId);
          await activityRepository.deleteEventsByIssueIds([
            _issueId,
          ], type: ActivityEventType.read);
          final changedAt = DateTime.now().microsecondsSinceEpoch;
          for (final log in logs) {
            final readAt = log.readAt.toUtc();
            await activityRepository.addEvent(
              LibraryActivityEvent(
                // New IDs, as Drive backup deletes the old ones elsewhere.
                id: "act-$changedAt-${log.id}",
                userId: "local-user",
                type: ActivityEventType.read,
                issueId: _issueId,
                seriesId: seriesId ?? 0,
                seriesName: seriesName,
                issueNumber: issueNumber,
                imageUrl: imageUrl,
                timestamp: readAt,
              ),
            );
          }
          await _holdReads();
        });

        ref.invalidate(issueMyDetailsProvider(_issueId));
      } finally {
        keepAlive.close();
      }
    });
    return wasSent;
  }

  /// Leaves time to correct the date, as Metron keeps every read it is sent.
  Future<void> _holdReads() => ref
      .read(issueUndoServiceProvider)
      .hold(_issueId, time: IssueUndoService.readHoldTime);
}
