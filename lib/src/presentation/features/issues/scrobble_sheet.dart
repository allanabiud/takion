import "dart:async";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_my_details_sheets.dart";
import "package:takion/src/presentation/features/issues/issue_share_util.dart";
import "package:takion/src/presentation/features/issues/series_subscription_toggle.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_model.dart";
import "package:takion/src/presentation/features/issues/providers/issue_series_resolver.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/reading_lists/add_to_local_reading_list_bottom_sheet.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/core/logging/app_logger.dart";

class _ScrobbleActionIcon extends StatelessWidget {
  const _ScrobbleActionIcon({
    required this.icon,
    required this.label,
    required this.color,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(icon),
          iconSize: 36,
          color: color,
          onPressed: onPressed,
        ),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

Future<void> showScrobbleSheet({
  required BuildContext context,
  required WidgetRef ref,
  required int issueId,
  String? sheetTitle,
  int? seriesId,
  bool? isSubscribed,
  DateTime? releaseDate,
  String? seriesName,
  String? issueNumber,
  String? imageUrl,
}) async {
  TakionBottomSheet.show<void>(
    context: context,
    title: sheetTitle ?? "Issue #$issueId",
    child: _ScrobbleSheetBody(
      issueId: issueId,
      seriesId: seriesId,
      issueContext: ScrobbleIssueContext(
        seriesId: seriesId,
        seriesName: seriesName,
        issueNumber: issueNumber,
        imageUrl: imageUrl,
      ),
      callerContext: context,
    ),
  );
}

class _ScrobbleSheetBody extends ConsumerStatefulWidget {
  const _ScrobbleSheetBody({
    required this.issueId,
    required this.seriesId,
    required this.issueContext,
    required this.callerContext,
  });

  final int issueId;
  final int? seriesId;
  final ScrobbleIssueContext issueContext;
  final BuildContext callerContext;

  @override
  ConsumerState<_ScrobbleSheetBody> createState() => _ScrobbleSheetBodyState();
}

/// Edits show immediately and save in the background. While any are unsaved,
/// what the user picked wins over what the database says.
class _ScrobbleSheetBodyState extends ConsumerState<_ScrobbleSheetBody> {
  late final ProviderContainer _container;

  /// Keeps the controller, and the context set on it, alive until the last
  /// save is done, which can be after the sheet closes.
  late final ProviderSubscription<AsyncValue<void>> _controllerSub;

  bool _isCollected = false;
  bool _isRead = false;
  bool _isWishlisted = false;
  int _rating = 0;
  bool _isSharing = false;

  Timer? _saveTimer;
  bool _isSaving = false;
  bool _saveQueued = false;
  bool _markedReadHere = false;

  bool get _hasUnsavedEdits => _isSaving || (_saveTimer?.isActive ?? false);

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
    _controllerSub = _container.listen(
      scrobbleIssueProvider(widget.issueId),
      (_, _) {},
    );
    _container
        .read(scrobbleIssueProvider(widget.issueId).notifier)
        .setContext(widget.issueContext);

    final status = ref.read(issueCollectionStatusProvider(widget.issueId));
    _isCollected = status?.isCollected ?? false;
    _isRead = status?.isRead ?? false;
    _isWishlisted = status?.isWishlisted ?? false;
    _rating = (status?.rating ?? 0).clamp(0, 5);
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

  void _queueSave({Duration after = Duration.zero}) {
    _saveTimer?.cancel();
    if (after == Duration.zero) {
      _save();
    } else {
      _saveTimer = Timer(after, _save);
    }
  }

  Future<void> _save() async {
    if (_isSaving) {
      _saveQueued = true;
      return;
    }

    _isSaving = true;
    do {
      _saveQueued = false;
      await _container
          .read(scrobbleIssueProvider(widget.issueId).notifier)
          .scrobble(
            addToCollection: _isCollected,
            markAsRead: _isRead,
            addToWishlist: _isWishlisted,
            rating: _rating,
            dateRead: _isRead ? DateTime.now().toUtc() : null,
          );
    } while (_saveQueued);
    _isSaving = false;

    if (mounted) {
      await _showSavedState();
    } else {
      _controllerSub.close();
    }
  }

  /// Reads the database directly because the status provider trails it, and
  /// showing an older status would undo the user's edit for a moment.
  Future<void> _showSavedState() async {
    if (_hasUnsavedEdits) return;
    final item = await _container
        .read(libraryRepositoryProvider)
        .getItemByIssueId(widget.issueId);
    final wishlistItem = await _container
        .read(wishlistRepositoryProvider)
        .getItemByIssueId(widget.issueId);
    if (!mounted || _hasUnsavedEdits) return;

    setState(() {
      _isCollected = item?.ownershipStatus == LibraryOwnershipStatus.owned;
      _isRead = item?.isRead ?? false;
      _isWishlisted =
          wishlistItem != null ||
          item?.ownershipStatus == LibraryOwnershipStatus.wishlist;
      _rating = (item?.rating ?? 0).clamp(0, 5);
    });
  }

  void _onStatusChanged(
    IssueCollectionStatus? previous,
    IssueCollectionStatus? next,
  ) {
    _showSavedState();

    if (_markedReadHere && (next?.isRead ?? false)) {
      _markedReadHere = false;
      _celebrateIfSeriesComplete();
    }
  }

  Future<void> _celebrateIfSeriesComplete() async {
    final seriesId = widget.seriesId;
    if (seriesId == null || seriesId <= 0) return;
    try {
      final isComplete = await _container.read(
        seriesAllIssuesReadProvider(seriesId).future,
      );
      if (isComplete && widget.callerContext.mounted) {
        HapticFeedback.heavyImpact();
        TakionAlerts.celebration(
          widget.callerContext,
          "Series Complete! 🎉 You finished this run!",
        );
      }
    } catch (e) {
      AppLogger.debug("Could not check whether the series is read", error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final callerContext = widget.callerContext;
    final issueId = widget.issueId;
    final submitError = ref.watch(
      scrobbleIssueProvider(issueId).select((state) => state.error),
    );
    ref.listen<IssueCollectionStatus?>(
      issueCollectionStatusProvider(issueId),
      _onStatusChanged,
    );

    final effectiveSeriesId =
        widget.seriesId ?? ref.watch(issueSeriesIdProvider(issueId)).value;
    final isSubscribed =
        effectiveSeriesId != null &&
        (ref
                .watch(seriesSubscriptionProvider(effectiveSeriesId))
                .value
                ?.isActive ??
            false);

    Color toggleColor(bool enabled) => enabled
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ScrobbleActionIcon(
              icon: _isCollected
                  ? Icons.inventory_2
                  : Icons.inventory_2_outlined,
              label: "Collected",
              color: toggleColor(_isCollected),
              onPressed: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _isCollected = !_isCollected;
                  if (_isCollected) _isWishlisted = false;
                });
                _queueSave();
              },
            ),
            const SizedBox(width: 32),
            _ScrobbleActionIcon(
              icon: _isRead
                  ? Icons.bookmark_added
                  : Icons.bookmark_added_outlined,
              label: "Read",
              color: toggleColor(_isRead),
              onPressed: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _isRead = !_isRead;
                  if (!_isRead) _rating = 0;
                });
                _queueSave();
              },
            ),
            const SizedBox(width: 32),
            _ScrobbleActionIcon(
              icon: _isWishlisted ? Icons.turned_in : Icons.turned_in_not,
              label: "Wishlist",
              color: toggleColor(_isWishlisted),
              onPressed: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _isWishlisted = !_isWishlisted;
                  if (_isWishlisted) _isCollected = false;
                });
                _queueSave();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 12),
        Center(
          child: RatingPicker(
            selectedRating: _rating,
            enabled: true,
            onChanged: (value) {
              HapticFeedback.selectionClick();
              setState(() {
                _rating = value;
                _isRead = true;
              });
              _queueSave(after: const Duration(milliseconds: 100));
            },
            onReset: () {
              HapticFeedback.lightImpact();
              setState(() {
                _rating = 0;
              });
              _queueSave();
            },
          ),
        ),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 8),
        if (effectiveSeriesId != null)
          _SubscribeTile(
            seriesId: effectiveSeriesId,
            initialSubscribed: isSubscribed,
            callerContext: callerContext,
          ),
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: const Text("Add to Reading List"),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => AddToLocalReadingListBottomSheet.show(
            context: callerContext,
            targetId: "issue-$issueId",
            isSeries: false,
          ),
        ),
        if (_isCollected)
          ListTile(
            leading: const Icon(Icons.library_books_outlined),
            title: const Text("My Details"),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showEditMyDetailsSheet(callerContext, ref, issueId),
          ),
        if (_isRead)
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text("Reading History"),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showReadingHistorySheet(callerContext, ref, issueId),
          ),
        ListTile(
          leading: _isSharing
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.share),
          title: const Text("Share"),
          trailing: const Icon(Icons.chevron_right),
          onTap: _isSharing
              ? null
              : () async {
                  setState(() => _isSharing = true);
                  try {
                    AppLogger.info("Share: fetching issue #$issueId details");
                    final repo = ref.read(catalogRepositoryProvider);
                    final details = await repo.getIssueDetails(issueId);

                    if (!context.mounted) return;

                    final resourceUrl = details.resourceUrl?.trim();
                    AppLogger.info(
                      "Share: issue #$issueId resourceUrl=$resourceUrl",
                    );

                    if (resourceUrl == null || resourceUrl.isEmpty) {
                      TakionAlerts.noShareUrl(callerContext, "issue");
                      return;
                    }

                    await shareIssueResourceUrl(callerContext, details);
                    AppLogger.info("Share: completed for issue #$issueId");
                  } catch (e) {
                    AppLogger.warning(
                      "Share: failed for issue #$issueId",
                      error: e,
                    );
                    if (context.mounted) {
                      TakionAlerts.error(
                        callerContext,
                        "Could not load issue details",
                      );
                    }
                  } finally {
                    if (context.mounted) {
                      setState(() => _isSharing = false);
                    }
                  }
                },
        ),
        if (submitError != null) ...[
          const SizedBox(height: 6),
          Text(
            () {
              final raw = submitError.toString().trim();
              var cleaned = raw
                  .replaceFirst(
                    RegExp(
                      r"^(Exception|StateError|DioException|PlatformException): ",
                    ),
                    "",
                  )
                  .trim();
              if (cleaned.isEmpty || cleaned.length > 120) {
                cleaned = "Something went wrong";
              }
              return cleaned;
            }(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }
}

class _SubscribeTile extends ConsumerStatefulWidget {
  final int seriesId;
  final bool initialSubscribed;
  final BuildContext callerContext;

  const _SubscribeTile({
    required this.seriesId,
    required this.initialSubscribed,
    required this.callerContext,
  });

  @override
  ConsumerState<_SubscribeTile> createState() => _SubscribeTileState();
}

class _SubscribeTileState extends ConsumerState<_SubscribeTile> {
  bool _isUpdating = false;
  bool? _optimisticSubscribed;

  @override
  Widget build(BuildContext context) {
    final subState = ref.watch(seriesSubscriptionProvider(widget.seriesId));
    final bool dbSubscribed = subState.hasValue
        ? (subState.value?.isActive ?? false)
        : widget.initialSubscribed;
    final subscribed = _optimisticSubscribed ?? dbSubscribed;

    return ListTile(
      enabled: !_isUpdating,
      leading: _isUpdating
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              subscribed
                  ? Icons.notifications_active
                  : Icons.notifications_outlined,
              color: subscribed ? Theme.of(context).colorScheme.error : null,
            ),
      title: Text(
        subscribed ? "Unsubscribe from Series" : "Subscribe to Series",
        style: subscribed
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
      onTap: _isUpdating
          ? null
          : () async {
              final target = !subscribed;
              HapticFeedback.lightImpact();
              setState(() {
                _optimisticSubscribed = target;
                _isUpdating = true;
              });
              final container = ref.container;
              try {
                await toggleSeriesSubscription(
                  context: widget.callerContext,
                  container: container,
                  enabled: target,
                  seriesId: widget.seriesId,
                );
              } catch (_) {
                if (mounted) {
                  setState(() {
                    _optimisticSubscribed = null;
                  });
                }
              } finally {
                if (mounted) {
                  setState(() {
                    _isUpdating = false;
                  });
                }
              }
            },
    );
  }
}
