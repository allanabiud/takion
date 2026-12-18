import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/commands/issue_undo_service.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_event_names.dart";
import "package:takion/src/presentation/features/issues/providers/issue_my_details_provider.dart";
import "package:takion/src/presentation/features/issues/providers/issue_series_resolver.dart";
import "package:takion/src/presentation/features/settings/providers/settings_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Lightweight metadata from the UI so the scrobble controller avoids a full details fetch.
class ScrobbleIssueContext {
  const ScrobbleIssueContext({
    this.seriesId,
    this.seriesName,
    this.issueNumber,
    this.imageUrl,
  });

  final int? seriesId;
  final String? seriesName;
  final String? issueNumber;
  final String? imageUrl;
}

final scrobbleIssueProvider = NotifierProvider.autoDispose
    .family<ScrobbleIssueController, AsyncValue<void>, int>(
      ScrobbleIssueController.new,
    );

class ScrobbleIssueController extends Notifier<AsyncValue<void>> {
  ScrobbleIssueController(this._issueId);

  final int _issueId;
  ScrobbleIssueContext? _context;

  void setContext(ScrobbleIssueContext context) {
    _context = context;
  }

  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  LibraryItemFormat _resolveDefaultFormat() {
    final setting = ref
        .read(collectionDefaultFormatProvider)
        .maybeWhen(data: (value) => value, orElse: () => null);
    switch (setting) {
      case CollectionDefaultFormat.digital:
        return LibraryItemFormat.digital;
      case CollectionDefaultFormat.both:
        return LibraryItemFormat.both;
      case CollectionDefaultFormat.print:
      case null:
        return LibraryItemFormat.print;
    }
  }

  /// Saves the sheet's state. A [rating] of 0 clears the rating, while null
  /// leaves it as it is.
  ///
  /// Set [isUndated] when the user does not know when they read it.
  ///
  /// Set [hold] to wait a moment before sending the change. This returns what
  /// was stored before, for [IssueUndoService.restore].
  Future<IssueSnapshot?> scrobble({
    bool hold = false,
    Duration holdTime = IssueUndoService.holdTime,
    DateTime? dateRead,
    int? rating,
    bool? addToCollection,
    bool? addToWishlist,
    bool? markAsRead,
    bool isUndated = false,
  }) async {
    final keepAlive = ref.keepAlive();
    state = const AsyncValue.loading();
    IssueSnapshot? before;

    state = await AsyncValue.guard(() async {
      try {
        AppLogger.info(
          "Scrobble started for issue #$_issueId: collection=$addToCollection, read=$markAsRead, wishlist=$addToWishlist, rating=$rating",
        );
        final libraryRepository = ref.read(libraryRepositoryProvider);

        final existing = await libraryRepository.getItemByIssueId(_issueId);
        final seriesId = await resolveIssueSeriesId(
          ref,
          _issueId,
          existingSeriesId: _context?.seriesId ?? existing?.metronSeriesId,
        );

        if (seriesId == null || seriesId <= 0) {
          throw StateError(
            "Could not save this issue because its series metadata is unavailable. "
            "Try refreshing the issue details, then save again.",
          );
        }

        final wasCollected =
            existing?.ownershipStatus == LibraryOwnershipStatus.owned;
        final wasWishlisted =
            existing?.ownershipStatus == LibraryOwnershipStatus.wishlist;
        final targetIsRead =
            markAsRead ?? (dateRead != null || (existing?.isRead ?? false));

        final wasRead = existing?.isRead ?? false;

        var targetIsCollected = addToCollection ?? wasCollected;
        // Only when it becomes read, or a read comic could never be removed.
        if (targetIsRead && !wasRead && !targetIsCollected) {
          final autoCollectSetting = ref
              .read(autoCollectOnReadProvider)
              .maybeWhen(data: (v) => v, orElse: () => false);
          if (autoCollectSetting) {
            targetIsCollected = true;
          }
        }

        final targetIsWishlisted = targetIsCollected
            ? false
            : (addToWishlist ?? wasWishlisted);
        final readAt = dateRead ?? DateTime.now().toUtc();
        final readLogs = await libraryRepository.getReadLogsByIssueId(_issueId);

        // Resolve metadata before opening database transaction so network is not held inside tx.
        final metadata = await _eventNames();
        final db = ref.read(driftDatabaseProvider);

        Future<void> deleteFirstRead() async {
          final firstReadAt = existing?.firstReadAt?.toUtc();
          if (!wasRead || firstReadAt == null) return;
          for (final log in readLogs) {
            if (log.readAt.toUtc().isAtSameMomentAs(firstReadAt)) {
              await libraryRepository.deleteReadLogById(log.id);
              AppLogger.info("Scrobble: deleted read log for issue #$_issueId");
              return;
            }
          }
        }

        Future<void> save() async {
          // Enforce strict mutual exclusivity across collection and wishlist
          if (targetIsCollected) {
            await ref
                .read(wishlistRepositoryProvider)
                .removeFromWishListByIssueId(_issueId);
          } else if (targetIsWishlisted) {
            if (wasCollected) {
              await libraryRepository.deleteItemByIssueId(_issueId);
            }
            await ref
                .read(wishlistRepositoryProvider)
                .addToWishList(
                  issueId: _issueId,
                  seriesId: seriesId,
                  seriesName: _context?.seriesName,
                  issueNumber: _context?.issueNumber,
                  imageUrl: _context?.imageUrl,
                );
          }

          if (!targetIsCollected && !targetIsRead && !targetIsWishlisted) {
            if (existing != null) {
              await deleteFirstRead();
              await libraryRepository.deleteItemByIssueId(_issueId);
            }
            await ref
                .read(wishlistRepositoryProvider)
                .removeFromWishListByIssueId(_issueId);
            await _recordActivityEvents(
              seriesId: seriesId,
              wasCollected: wasCollected,
              isCollected: false,
              wasWishlisted: wasWishlisted,
              isWishlisted: false,
              wasRead: wasRead,
              isRead: false,
              wasRating: existing?.rating,
              isRating: null,
              resolvedNames: metadata,
            );
            AppLogger.info("Scrobble: deleted item for issue #$_issueId");
            return;
          }

          final effectiveRating = (rating != null && rating > 0)
              ? rating
              : (rating == null ? existing?.rating : null);
          final sanitizedRating =
              (effectiveRating != null && effectiveRating > 0)
              ? effectiveRating
              : null;

          await libraryRepository.upsertItem(
            metronIssueId: _issueId,
            metronSeriesId: seriesId,
            ownershipStatus: targetIsCollected
                ? LibraryOwnershipStatus.owned
                : (targetIsWishlisted
                      ? LibraryOwnershipStatus.wishlist
                      : LibraryOwnershipStatus.notOwned),
            isRead: targetIsRead,
            rating: targetIsRead ? sanitizedRating : null,
            firstReadAt: targetIsRead
                ? (wasRead
                      ? existing?.firstReadAt
                      : (isUndated ? null : readAt))
                : (() {
                    if (existing?.firstReadAt == null) return null;
                    final remaining = readLogs
                        .where(
                          (log) =>
                              log.readAt.toUtc().toIso8601String() !=
                              existing!.firstReadAt!.toUtc().toIso8601String(),
                        )
                        .toList();
                    if (remaining.isEmpty) return null;
                    remaining.sort((a, b) => a.readAt.compareTo(b.readAt));
                    return remaining.first.readAt;
                  })(),
            format: existing?.format ?? _resolveDefaultFormat(),
            // The sheet does not edit these, so carry them over.
            quantityOwned: existing?.quantityOwned ?? 1,
            purchaseDate: existing?.purchaseDate,
            conditionGrade: existing?.conditionGrade,
            notes: existing?.notes,
            acquiredOn:
                existing?.acquiredOn ?? dateRead ?? DateTime.now().toUtc(),
          );

          if (targetIsRead && !wasRead && isUndated) {
            await libraryRepository.addUndatedRead(
              metronIssueId: _issueId,
              rating: sanitizedRating,
            );
          } else if (targetIsRead && !wasRead) {
            await libraryRepository.addReadLog(
              metronIssueId: _issueId,
              readAt: readAt,
              rating: sanitizedRating,
            );
            AppLogger.info(
              "Scrobble: created read log for issue #$_issueId at $readAt",
            );
          } else if (!targetIsRead) {
            await deleteFirstRead();
          }
          await _recordActivityEvents(
            seriesId: seriesId,
            wasCollected: wasCollected,
            isCollected: targetIsCollected,
            wasWishlisted: wasWishlisted,
            isWishlisted: targetIsWishlisted,
            wasRead: wasRead,
            isRead: targetIsRead,
            readAt: isUndated ? null : readAt,
            wasRating: existing?.rating,
            isRating: rating,
            resolvedNames: metadata,
          );
        }

        final undo = ref.read(issueUndoServiceProvider);
        await db.transaction(() async {
          if (hold) before = await undo.capture(_issueId);
          await save();
          if (hold) await undo.hold(_issueId, time: holdTime);
        });

        AppLogger.info("Scrobble completed for issue #$_issueId");
        ref.invalidate(issueMyDetailsProvider(_issueId));
      } finally {
        keepAlive.close();
      }
    });
    return state.hasError ? null : before;
  }

  Future<void> _recordActivityEvents({
    required int seriesId,
    required bool wasCollected,
    required bool isCollected,
    required bool wasWishlisted,
    required bool isWishlisted,
    required bool wasRead,
    required bool isRead,
    DateTime? readAt,
    int? wasRating,
    int? isRating,
    IssueEventNames? resolvedNames,
  }) async {
    final metadata = resolvedNames ?? await _eventNames();

    final repository = ref.read(activityRepositoryProvider);

    if (isCollected && !wasCollected) {
      await repository.addEvent(
        LibraryActivityEvent(
          id: "act-col-$_issueId-${DateTime.now().microsecondsSinceEpoch}",
          userId: "local-user",
          type: ActivityEventType.collected,
          issueId: _issueId,
          seriesId: seriesId,
          seriesName: metadata.seriesName,
          issueNumber: metadata.issueNumber,
          imageUrl: metadata.imageUrl,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    } else if (!isCollected && wasCollected) {
      await repository.deleteEventsByIssueIds([
        _issueId,
      ], type: ActivityEventType.collected);
    }

    if (isWishlisted && !wasWishlisted) {
      await repository.addEvent(
        LibraryActivityEvent(
          id: "act-wsh-$_issueId-${DateTime.now().microsecondsSinceEpoch}",
          userId: "local-user",
          type: ActivityEventType.wishlisted,
          issueId: _issueId,
          seriesId: seriesId,
          seriesName: metadata.seriesName,
          issueNumber: metadata.issueNumber,
          imageUrl: metadata.imageUrl,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    } else if (!isWishlisted && wasWishlisted) {
      await repository.deleteEventsByIssueIds([
        _issueId,
      ], type: ActivityEventType.wishlisted);
    }

    // The log is sorted by date, so a read on an unknown one has no place.
    if (isRead && !wasRead && readAt != null) {
      await repository.addEvent(
        LibraryActivityEvent(
          id: "act-read-$_issueId-${DateTime.now().microsecondsSinceEpoch}",
          userId: "local-user",
          type: ActivityEventType.read,
          issueId: _issueId,
          seriesId: seriesId,
          seriesName: metadata.seriesName,
          issueNumber: metadata.issueNumber,
          imageUrl: metadata.imageUrl,
          timestamp: readAt.toUtc(),
        ),
      );
    } else if (!isRead && wasRead) {
      await repository.deleteEventsByIssueIds([
        _issueId,
      ], type: ActivityEventType.read);
    }
  }

  /// The names the page already shows, completed with what is stored.
  Future<IssueEventNames> _eventNames() async {
    final stored = await storedIssueNames(
      ref.read(driftDatabaseProvider),
      _issueId,
    );
    final cover = _context?.imageUrl;
    return (
      seriesId: stored.seriesId,
      seriesName: _context?.seriesName ?? stored.seriesName,
      issueNumber: _context?.issueNumber ?? stored.issueNumber,
      imageUrl: cover == null || cover.isEmpty ? stored.imageUrl : cover,
    );
  }

  void reset() {
    state = const AsyncValue.data(null);
  }
}
