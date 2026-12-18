import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_my_details_sheets.dart";
import "package:takion/src/presentation/features/issues/issue_details/read_date_sheets.dart";
import "package:takion/src/presentation/features/issues/issue_share_util.dart";
import "package:takion/src/presentation/features/issues/issue_status_editor.dart";
import "package:takion/src/presentation/features/issues/providers/issue_series_resolver.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/series_subscription_toggle.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/add_to_local_reading_list_bottom_sheet.dart";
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
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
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
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.standardDuration),
          curve: AppMotion.standard,
          alignment: Alignment.topCenter,
          child: isRead
              ? SpacedPadding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(
                    child: RatingPicker(
                      selectedRating: rating,
                      enabled: true,
                      onChanged: setRating,
                      onReset: clearRating,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const VGap(12),
        SheetRows(
          children: [
            if (effectiveSeriesId != null)
              _SubscribeTile(
                seriesId: effectiveSeriesId,
                initialSubscribed: isSubscribed,
                callerContext: callerContext,
              ),
            SettingsRow(
              icon: Icons.playlist_add,
              title: "Add to reading list",
              onTap: () => AddToLocalReadingListBottomSheet.show(
                context: callerContext,
                ids: [issueId],
                isSeries: false,
              ),
            ),
            if (isCollected)
              SettingsRow(
                icon: Icons.library_books_outlined,
                title: "My details",
                onTap: () =>
                    showEditMyDetailsSheet(callerContext, ref, issueId),
              ),
            if (isRead)
              SettingsRow(
                icon: Icons.history,
                title: "Read date",
                onTap: () => showReadDates(callerContext, issueId),
              ),
            SettingsRow(
              icon: Icons.share,
              isBusy: _isSharing,
              title: "Share",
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
          const VGap(6),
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

    return SettingsRow(
      icon: subscribed
          ? Icons.notifications_active
          : Icons.notifications_outlined,
      isBusy: _isUpdating,
      isDestructive: subscribed,
      title: subscribed ? "Unsubscribe from series" : "Subscribe to series",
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
