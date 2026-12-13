import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_about_content.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_action_panel.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueDetailsSheet extends StatelessWidget {
  const IssueDetailsSheet({
    super.key,
    required this.scrollController,
    required this.issue,
    required this.issueId,
    required this.isLoaded,
    required this.displayTitle,
    required this.isSubscribed,
    required this.onNavigateToSeries,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  final ScrollController scrollController;
  final IssueDetails issue;
  final int issueId;

  /// False while [issue] is still the one shown before.
  final bool isLoaded;
  final String displayTitle;
  final bool isSubscribed;
  final VoidCallback? onNavigateToSeries;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  List<Widget> _buildMeta(BuildContext context) {
    final theme = Theme.of(context);
    final series = issue.series;
    final year = series?.yearBegan;

    return [
      if (series != null)
        DetailLink(
          label: year == null || year <= 0
              ? series.name
              : "${series.name} ($year)",
          onTap: onNavigateToSeries,
          trailing: isSubscribed
              ? Tooltip(
                  message: "Subscribed",
                  child: Icon(
                    Icons.notifications_active,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                )
              : null,
        ),
    ];
  }

  /// The publisher and the release date, at opposite ends of one line.
  Widget? _buildRelease(BuildContext context) {
    final publisher = issue.publisher;
    final date = issue.storeDate ?? issue.coverDate;
    if (publisher == null && date == null) return null;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      children: [
        if (publisher != null)
          DetailLink(
            label: publisher.name,
            onTap: () => context.pushRoute(
              PublisherDetailsRoute(publisherId: publisher.id),
            ),
          ),
        if (date != null) DetailMetaText(DateFormatter.comicDate(date)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: DetailLayout.sheetRadius,
      clipBehavior: Clip.antiAlias,
      child: FadeInOnce(
        child: CustomScrollView(
          controller: scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: DetailSheetHeader(
                title: displayTitle,
                meta: _buildMeta(context),
                footer: _buildRelease(context),
                favorite: FavoriteToggleButton(
                  isFavorite: isFavorite,
                  onToggleFavorite: onToggleFavorite,
                ),
                actions: IssueActionPanel(
                  key: ValueKey("actions-$issueId"),
                  issueId: issueId,
                  enabled: isLoaded,
                  issueContext: isLoaded
                      ? ScrobbleIssueContext(
                          seriesId: issue.series?.id,
                          seriesName: issue.series?.name,
                          issueNumber: issue.number,
                          imageUrl: issue.image,
                        )
                      : const ScrobbleIssueContext(),
                ),
              ),
            ),
            IssueAboutContent(issue: issue),
            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.paddingOf(context).bottom + 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
