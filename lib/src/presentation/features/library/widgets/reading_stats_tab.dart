import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";
import "package:takion/src/presentation/features/library/widgets/library_charts.dart";
import "package:takion/src/presentation/features/library/widgets/period_stats_sections.dart";
import "package:takion/src/presentation/features/library/widgets/reading_goal_card.dart";
import "package:takion/src/presentation/features/library/widgets/stat_card.dart";
import "package:takion/src/presentation/features/library/widgets/streak_calendar_widget.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";

class ReadingStatsTab extends ConsumerStatefulWidget {
  const ReadingStatsTab({super.key});

  @override
  ConsumerState<ReadingStatsTab> createState() => _ReadingStatsTabState();
}

class _ReadingStatsTabState extends ConsumerState<ReadingStatsTab>
    with AutomaticKeepAliveClientMixin {
  LibraryFilter _filter = LibraryFilter.month;

  /// What is on screen. It stays until the next period has loaded, so that
  /// values animate to their new ones.
  (LibraryFilter, ReadingPeriodStats)? _shown;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final statsAsync = ref.watch(readingPeriodStatsProvider(_filter));
    if (statsAsync.value case final stats?) _shown = (_filter, stats);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(remoteCollectionStatsProvider);
        ref.invalidate(readingPeriodStatsProvider);
        await ref.read(readingPeriodStatsProvider(_filter).future);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PeriodSelector(
              selected: _filter,
              onSelected: (filter) => setState(() => _filter = filter),
            ),
            const SizedBox(height: 16),
            if (_shown case (final filter, final stats))
              _PeriodReading(filter: filter, stats: stats)
            else if (statsAsync.hasError)
              const EmptyContentState(
                icon: Icons.error_outline,
                message: "Could not load your reading stats.",
              )
            else
              const PeriodStatsSkeleton(),
            if (_shown case (_, final stats))
              StatsSection(
                title: "Overall",
                padded: false,
                child: _ReadingTotals(stats: stats),
              ),
            const SizedBox(height: 24),
            const ReadingGoalCard(),
            const SizedBox(height: 24),
            const StreakCalendarWidget(),
            const SizedBox(height: 24),
            const _ReadingHistoryTile(),
          ],
        ),
      ),
    );
  }
}

class _PeriodReading extends StatelessWidget {
  const _PeriodReading({required this.filter, required this.stats});

  final LibraryFilter filter;
  final ReadingPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    int? change(int current, int? previous) =>
        previous == null ? null : current - previous;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatCardGrid(
          cards: [
            StatCard(
              icon: Icons.menu_book,
              value: "${stats.reads}",
              label: "Read",
              color: colors.primary,
              change: change(stats.reads, stats.previousReads),
            ),
            StatCard(
              icon: Icons.calendar_today_outlined,
              value: "${stats.activeDays}",
              label: "Reading days",
              color: colors.secondary,
              change: change(stats.activeDays, stats.previousActiveDays),
            ),
            StatCard(
              icon: Icons.star_half,
              value: stats.averageRating?.toStringAsFixed(1) ?? "--",
              label: "Average rating",
              color: colors.tertiary,
            ),
            StatCard(
              icon: Icons.local_fire_department,
              value: "${stats.bestStreak}",
              label: "Best streak",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.collections_bookmark_outlined,
              value: "${stats.seriesRead}",
              label: "Series",
              color: colors.secondary,
            ),
            StatCard(
              icon: Icons.replay,
              value: "${stats.rereads}",
              label: "Re-reads",
              color: colors.tertiary,
            ),
          ],
        ),
        PeriodComparisonNote(filter: filter),
        TrendSection(
          title: "Reading trends",
          unit: "read",
          perDay: stats.readsPerDay,
          filter: filter,
        ),
        // A week's trend already shows each day.
        if (filter != LibraryFilter.week && stats.readsPerDay.isNotEmpty)
          StatsSection(
            title: "Days you read",
            child: StatBarTable(
              items: totalsByWeekday(stats.readsPerDay),
              labelWidth: 40,
            ),
          ),
        if (stats.ratings.isNotEmpty)
          StatsSection(
            title: "Your ratings",
            child: StatBarTable(
              items: [
                for (var stars = 5; stars >= 1; stars--)
                  MapEntry(
                    stars == 1 ? "1 star" : "$stars stars",
                    stats.ratings[stars] ?? 0,
                  ),
              ],
              labelWidth: 56,
              color: colors.tertiary,
            ),
          ),
        RankingSections(rankings: stats.rankings),
        if (stats.recent.isNotEmpty)
          StatsSection(
            title: "Recently finished",
            padded: false,
            child: Column(
              children: [
                for (final (i, read) in stats.recent.indexed)
                  _RecentReadTile(
                    read,
                    isFirst: i == 0,
                    isLast: i == stats.recent.length - 1,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RecentReadTile extends StatelessWidget {
  const _RecentReadTile(
    this.read, {
    required this.isFirst,
    required this.isLast,
  });

  final RecentRead read;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IssueListTile(
      issue: IssueList(
        id: read.issueId,
        name: read.seriesName,
        number: read.issueNumber,
        series: Series(
          id: read.seriesId,
          name: read.seriesName,
          volume: read.seriesVolume,
          yearBegan: read.seriesYearBegan,
        ),
        image: read.imageUrl,
        coverDate: read.coverDate,
        storeDate: read.storeDate,
        modified: null,
      ),
      isFirst: isFirst,
      isLast: isLast,
      isCollected: read.isOwned,
      isRead: true,
      rating: read.rating,
      onTap: () => context.pushRoute(IssueDetailsRoute(issueId: read.issueId)),
    );
  }
}

/// Figures that do not depend on the selected period.
class _ReadingTotals extends ConsumerWidget {
  const _ReadingTotals({required this.stats});

  final ReadingPeriodStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final totals = ref.watch(collectionStatsProvider).value;
    final read = totals?.readCount ?? 0;
    final unread = totals?.unreadCount ?? 0;
    final percent = read + unread == 0 ? 0 : read * 100 / (read + unread);

    return StatCardGrid(
      cards: [
        StatCard(
          icon: Icons.local_fire_department,
          value: "${stats.currentStreak}",
          label: "Current streak",
          color: colors.primary,
        ),
        StatCard(
          icon: Icons.emoji_events_outlined,
          value: "${stats.longestStreak}",
          label: "Longest streak",
          color: colors.secondary,
        ),
        StatCard(
          icon: Icons.percent,
          value: "${percent.toStringAsFixed(0)}%",
          label: "Library read",
          color: colors.tertiary,
        ),
        StatCard(
          icon: Icons.bookmark_border,
          value: "$unread",
          label: "Still to read",
          color: colors.primary,
        ),
      ],
    );
  }
}

class _ReadingHistoryTile extends StatelessWidget {
  const _ReadingHistoryTile();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.group),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.group),
          onTap: () => context.pushRoute(const ReadingHistoryRoute()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.history, color: theme.colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Reading history",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "View all comics you have read",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
