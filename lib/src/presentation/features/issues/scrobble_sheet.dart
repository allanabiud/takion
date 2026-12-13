import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_my_details_sheets.dart";
import "package:takion/src/presentation/features/issues/issue_share_util.dart";
import "package:takion/src/presentation/features/issues/issue_status_editor.dart";
import "package:takion/src/presentation/features/issues/providers/issue_series_resolver.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/issues/series_subscription_toggle.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/reading_lists/add_to_local_reading_list_bottom_sheet.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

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

class _ScrobbleSheetBodyState extends ConsumerState<_ScrobbleSheetBody>
    with IssueStatusEditor {
  bool _isSharing = false;

  @override
  int get issueId => widget.issueId;

  @override
  ScrobbleIssueContext get issueContext => widget.issueContext;

  @override
  BuildContext get alertContext => widget.callerContext;

  @override
  Widget build(BuildContext context) {
    final callerContext = widget.callerContext;
    final submitError = ref.watch(
      scrobbleIssueProvider(issueId).select((state) => state.error),
    );
    listenToStatus();

    final effectiveSeriesId =
        widget.seriesId ?? ref.watch(issueSeriesIdProvider(issueId)).value;
    final isSubscribed =
        effectiveSeriesId != null &&
        (ref
                .watch(seriesSubscriptionProvider(effectiveSeriesId))
                .value
                ?.isActive ??
            false);

    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 3,
            children: [
              Expanded(
                child: ConnectedToggle(
                  label: "Collected",
                  icon: isCollected
                      ? Icons.inventory_2
                      : Icons.inventory_2_outlined,
                  isOn: isCollected,
                  isFirst: true,
                  isLast: false,
                  stacked: true,
                  onTap: () => setCollected(!isCollected),
                ),
              ),
              Expanded(
                child: ConnectedToggle(
                  label: "Read",
                  icon: isRead
                      ? Icons.bookmark_added
                      : Icons.bookmark_added_outlined,
                  isOn: isRead,
                  isFirst: false,
                  isLast: false,
                  stacked: true,
                  onTap: () => setRead(!isRead),
                ),
              ),
              Expanded(
                child: ConnectedToggle(
                  label: "Wishlist",
                  icon: isWishlisted ? Icons.turned_in : Icons.turned_in_not,
                  isOn: isWishlisted,
                  isFirst: false,
                  isLast: true,
                  stacked: true,
                  onColor: colors.tertiaryContainer,
                  onForeground: colors.onTertiaryContainer,
                  onTap: () => setWishlisted(!isWishlisted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: RatingPicker(
            selectedRating: rating,
            enabled: true,
            onChanged: setRating,
            onReset: clearRating,
          ),
        ),
        const SizedBox(height: 12),
        _GroupedRows(
          children: [
            if (effectiveSeriesId != null)
              _SubscribeTile(
                seriesId: effectiveSeriesId,
                initialSubscribed: isSubscribed,
                callerContext: callerContext,
              ),
            ListTile(
              leading: const Icon(Icons.playlist_add),
              title: const Text("Add to reading list"),
              onTap: () => AddToLocalReadingListBottomSheet.show(
                context: callerContext,
                targetId: "issue-$issueId",
                isSeries: false,
              ),
            ),
            if (isCollected)
              ListTile(
                leading: const Icon(Icons.library_books_outlined),
                title: const Text("My details"),
                onTap: () =>
                    showEditMyDetailsSheet(callerContext, ref, issueId),
              ),
            if (isRead)
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text("Reading history"),
                onTap: () =>
                    showReadingHistorySheet(callerContext, ref, issueId),
              ),
            ListTile(
              leading: _isSharing
                  ? const SizedBox(width: 24, height: 24, child: StarLoader())
                  : const Icon(Icons.share),
              title: const Text("Share"),
              onTap: _isSharing
                  ? null
                  : () async {
                      setState(() => _isSharing = true);
                      try {
                        AppLogger.info(
                          "Share: fetching issue #$issueId details",
                        );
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
          ],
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

class _GroupedRows extends StatelessWidget {
  const _GroupedRows({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, child) in children.indexed)
        GroupedSurface(
          isFirst: i == 0,
          isLast: i == children.length - 1,
          horizontalMargin: 0,
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: child,
        ),
    ],
  );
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
          ? const SizedBox(width: 24, height: 24, child: StarLoader())
          : Icon(
              subscribed
                  ? Icons.notifications_active
                  : Icons.notifications_outlined,
              color: subscribed ? Theme.of(context).colorScheme.error : null,
            ),
      title: Text(
        subscribed ? "Unsubscribe from series" : "Subscribe to series",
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
