import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_action_panel.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_series_row.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_about_content.dart";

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

  Widget _buildTitleSubtitle(BuildContext context) {
    final theme = Theme.of(context);
    final publisher = issue.publisher;
    final dateToShow = issue.storeDate ?? issue.coverDate;
    final formattedDate = dateToShow != null
        ? DateFormatter.comicDate(dateToShow)
        : null;

    return Row(
      children: [
        if (publisher != null)
          GestureDetector(
            onTap: () => context.pushRoute(
              PublisherDetailsRoute(publisherId: publisher.id),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  publisher.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ),
        const Spacer(),
        if (formattedDate != null)
          Text(
            formattedDate,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: CustomScrollView(
          controller: scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Container(
                        width: 32,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.4,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            // Lines up the first line with the button.
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              displayTitle,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Transform.translate(
                          // Puts the heart itself on the right margin.
                          offset: const Offset(12, 0),
                          child: IconButton(
                            tooltip: isFavorite
                                ? "Remove from favorites"
                                : "Add to favorites",
                            onPressed: onToggleFavorite,
                            color: isFavorite
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                            icon: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _buildTitleSubtitle(context),
                    if (issue.series case final series?)
                      IssueSeriesRow(
                        series: series,
                        isSubscribed: isSubscribed,
                        onOpen: onNavigateToSeries,
                      )
                    else
                      const SizedBox(height: 12),
                    const SizedBox(height: 4),
                    IssueActionPanel(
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
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: IssueAboutContent(issue: issue, issueId: issueId),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.of(context).padding.bottom + 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
