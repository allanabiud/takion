import "dart:async";

import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/issue_undo_service.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_model.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";

typedef IssueStatusValues = ({
  bool isCollected,
  bool isRead,
  bool isWishlisted,
  int rating,
});

/// Lets a widget edit whether an issue is collected, read and wishlisted, and
/// its rating.
///
/// Edits show immediately and save in the background. While any are unsaved,
/// what the user picked wins over what the database says.
mixin IssueStatusEditor<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  int get issueId;
  ScrobbleIssueContext get issueContext;

  /// Where to show messages. It can outlive this widget.
  BuildContext get alertContext;

  late final ProviderContainer container;

  /// Keeps the controller, and the context set on it, alive until the last
  /// save is done, which can be after this widget is gone.
  late final ProviderSubscription<AsyncValue<void>> _controllerSub;

  bool isCollected = false;
  bool isRead = false;
  bool isWishlisted = false;
  int rating = 0;

  Timer? _saveTimer;
  bool _isSaving = false;
  bool _saveQueued = false;
  bool _markedReadHere = false;
  IssueStatusValues? _valuesBeforeEdit;

  bool get _hasUnsavedEdits => _isSaving || (_saveTimer?.isActive ?? false);

  IssueStatusValues get values => (
    isCollected: isCollected,
    isRead: isRead,
    isWishlisted: isWishlisted,
    rating: rating,
  );

  @override
  void initState() {
    super.initState();
    container = ProviderScope.containerOf(context, listen: false);
    _controllerSub = container.listen(
      scrobbleIssueProvider(issueId),
      (_, _) {},
    );
    updateIssueContext();

    final status = ref.read(issueCollectionStatusProvider(issueId));
    isCollected = status?.isCollected ?? false;
    isRead = status?.isRead ?? false;
    isWishlisted = status?.isWishlisted ?? false;
    rating = (status?.rating ?? 0).clamp(0, 5);
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      // Providers cannot change while the widget tree is being torn down.
      scheduleMicrotask(_save);
    } else if (!_isSaving) {
      _controllerSub.close();
    }
    super.dispose();
  }

  /// Call when [issueContext] changes.
  void updateIssueContext() => container
      .read(scrobbleIssueProvider(issueId).notifier)
      .setContext(issueContext);

  /// Call from build.
  void listenToStatus() => ref.listen<IssueCollectionStatus?>(
    issueCollectionStatusProvider(issueId),
    _onStatusChanged,
  );

  void setCollected(bool value) => _edit(() {
    isCollected = value;
    if (value) isWishlisted = false;
  });

  void setRead(bool value) => _edit(() {
    isRead = value;
    if (!value) rating = 0;
  });

  void setWishlisted(bool value) => _edit(() {
    isWishlisted = value;
    if (value) isCollected = false;
  });

  /// Rating an issue also marks it as read.
  void setRating(int value) => _edit(() {
    rating = value;
    isRead = true;
  }, saveAfter: const Duration(milliseconds: 100));

  void clearRating() => _edit(() => rating = 0);

  /// Called when edits start, with the values before them.
  void onEdited(IssueStatusValues before) {}

  /// Called after edits are saved, even if this widget is gone by then.
  /// [snapshot] is what was stored before them.
  void onSaved(
    IssueStatusValues before,
    IssueStatusValues after,
    IssueSnapshot snapshot,
  ) {}

  void _edit(VoidCallback change, {Duration saveAfter = Duration.zero}) {
    HapticFeedback.lightImpact();
    final before = values;
    _valuesBeforeEdit ??= before;
    setState(change);
    if (isRead && !before.isRead) _markedReadHere = true;
    onEdited(before);

    _saveTimer?.cancel();
    if (saveAfter == Duration.zero) {
      _save();
    } else {
      _saveTimer = Timer(saveAfter, _save);
    }
  }

  Future<void> _save() async {
    if (_isSaving) {
      _saveQueued = true;
      return;
    }

    _isSaving = true;
    IssueSnapshot? firstSnapshot;
    do {
      _saveQueued = false;
      final snapshot = await container
          .read(scrobbleIssueProvider(issueId).notifier)
          .scrobble(
            hold: true,
            holdTime: isRead && !(_valuesBeforeEdit?.isRead ?? isRead)
                ? IssueUndoService.readHoldTime
                : IssueUndoService.holdTime,
            addToCollection: isCollected,
            markAsRead: isRead,
            addToWishlist: isWishlisted,
            rating: rating,
            dateRead: isRead ? DateTime.now().toUtc() : null,
          );
      firstSnapshot ??= snapshot;
    } while (_saveQueued);
    _isSaving = false;

    final before = _valuesBeforeEdit;
    if (!(_saveTimer?.isActive ?? false)) _valuesBeforeEdit = null;
    if (before != null && firstSnapshot != null) {
      onSaved(before, values, firstSnapshot);
    }

    if (mounted) {
      await showSavedState();
    } else {
      _controllerSub.close();
    }
  }

  /// Reads the database directly because the status provider trails it, and
  /// showing an older status would undo the user's edit for a moment.
  Future<void> showSavedState() async {
    if (_hasUnsavedEdits) return;
    final item = await container
        .read(libraryRepositoryProvider)
        .getItemByIssueId(issueId);
    final wishlistItem = await container
        .read(wishlistRepositoryProvider)
        .getItemByIssueId(issueId);
    if (!mounted || _hasUnsavedEdits) return;

    setState(() {
      isCollected = item?.ownershipStatus == LibraryOwnershipStatus.owned;
      isRead = item?.isRead ?? false;
      isWishlisted =
          wishlistItem != null ||
          item?.ownershipStatus == LibraryOwnershipStatus.wishlist;
      rating = (item?.rating ?? 0).clamp(0, 5);
    });
  }

  void _onStatusChanged(
    IssueCollectionStatus? previous,
    IssueCollectionStatus? next,
  ) {
    showSavedState();

    if (_markedReadHere && (next?.isRead ?? false)) {
      _markedReadHere = false;
      _celebrateIfSeriesComplete();
    }
  }

  Future<void> _celebrateIfSeriesComplete() async {
    final seriesId = issueContext.seriesId;
    if (seriesId == null || seriesId <= 0) return;
    try {
      final isComplete = await container.read(
        seriesAllIssuesReadProvider(seriesId).future,
      );
      final target = alertContext;
      if (isComplete && target.mounted) {
        HapticFeedback.heavyImpact();
        TakionAlerts.celebration(
          target,
          "Series complete! You finished this run 🎉",
        );
      }
    } catch (e) {
      AppLogger.debug("Could not check whether the series is read", error: e);
    }
  }
}
