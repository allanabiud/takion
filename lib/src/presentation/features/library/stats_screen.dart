import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";
import "package:takion/src/presentation/features/library/widgets/day_read_history_sheet.dart";
import "package:takion/src/presentation/features/library/widgets/library_charts.dart";
import "package:takion/src/presentation/features/library/widgets/period_stats_sections.dart";
import "package:takion/src/presentation/features/library/widgets/reading_goal_card.dart";
import "package:takion/src/presentation/features/library/widgets/reading_week.dart";
import "package:takion/src/presentation/features/library/widgets/stat_card.dart";
import "package:takion/src/presentation/features/library/widgets/streak_calendar_widget.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

const _gap = VGap(24);

/// Everything the app counts: the totals of the whole library, the streak and
/// goal, and then what was read and collected in a chosen period.
@RoutePage()
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key, this.day});

  /// Opens with what was read on this day.
  final DateTime? day;

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  final _scrollController = ScrollController();
  LibraryFilter _filter = LibraryFilter.month;

  /// What is on screen. It stays until the next period has loaded, so that
  /// values animate to their new ones.
  ({
    LibraryFilter filter,
    ReadingPeriodStats reading,
    CollectionPeriodStats collection,
  })?
  _shown;

  @override
  void initState() {
    super.initState();
    if (widget.day case final day?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showDayReadHistorySheet(context, day);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(remoteCollectionStatsProvider);
    ref.invalidate(readingPeriodStatsProvider);
    ref.invalidate(collectionPeriodStatsProvider);
    await ref.read(readingPeriodStatsProvider(_filter).future);
  }

  @override
  Widget build(BuildContext context) {
    final readingAsync = ref.watch(readingPeriodStatsProvider(_filter));
    final collectionAsync = ref.watch(collectionPeriodStatsProvider(_filter));
    if ((readingAsync.value, collectionAsync.value) case (
      final reading?,
      final collection?,
    )) {
      _shown = (filter: _filter, reading: reading, collection: collection);
    }
    final shown = _shown;
    final recent = shown?.reading.recent.take(5).toList() ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Stats"),
        actions: [
          IconButton(
            tooltip: "Share stats",
            icon: const Icon(Icons.share_outlined),
            onPressed: () =>
                context.pushRoute(ShareStatsRoute(filter: _filter)),
          ),
        ],
      ),
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            top: 8,
            bottom: FloatingDock.bottomSpace(context) + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _WholeLibrary(longestStreak: shown?.reading.longestStreak),
              _gap,
              const SpacedPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ReadingWeek(),
              ),
              const VGap(12),
              const ReadingGoalCard(),
              _gap,
              const StreakCalendarWidget(),
              _gap,
              PeriodSelector(
                selected: _filter,
                onSelected: (filter) => setState(() => _filter = filter),
              ),
              if (shown != null) ...[
                _Reading(filter: shown.filter, stats: shown.reading),
                _Collecting(filter: shown.filter, stats: shown.collection),
                _Rankings(
                  read: shown.reading.rankings,
                  collected: shown.collection.rankings,
                ),
                if (recent.isNotEmpty)
                  StatsSection(
                    title: "Recently finished",
                    hasPanel: false,
                    child: Column(
                      children: [
                        for (final (i, read) in recent.indexed)
                          _RecentReadTile(
                            read,
                            isFirst: i == 0,
                            isLast: i == recent.length - 1,
                          ),
                      ],
                    ),
                  ),
              ] else if (readingAsync.hasError || collectionAsync.hasError)
                const EmptyContentState(
                  icon: Icons.error_outline,
                  message: "Could not load your stats.",
                )
              else ...[
                const VGap(24),
                const PeriodStatsSkeleton(),
              ],
              _gap,
              TileGroup(
                rows: [
                  [
                    (corners) => PageLinkTile(
                      icon: Icons.history,
                      label: "Reading history",
                      corners: corners,
                      onTap: () =>
                          context.pushRoute(const ReadingHistoryRoute()),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int? _change(int current, int? previous) =>
    previous == null ? null : current - previous;

class _Reading extends StatelessWidget {
  const _Reading({required this.filter, required this.stats});

  final LibraryFilter filter;
  final ReadingPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatsSection(
          title: "Reading",
          hasPanel: false,
          child: TrendPanel(
            total: stats.reads,
            label: stats.reads == 1 ? "comic read" : "comics read",
            unit: "read",
            change: _change(stats.reads, stats.previousReads),
            perDay: stats.readsPerDay,
            filter: filter,
          ),
        ),
        const VGap(8),
        StatCardGrid(
          cards: [
            StatCard(
              icon: Icons.calendar_today_outlined,
              value: "${stats.activeDays}",
              label: "Reading days",
              color: colors.primary,
              change: _change(stats.activeDays, stats.previousActiveDays),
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
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.replay,
              value: "${stats.rereads}",
              label: "Re-reads",
              color: colors.primary,
            ),
          ],
        ),
        PeriodComparisonNote(filter: filter),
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
            child: _Ratings(
              ratings: stats.ratings,
              average: stats.averageRating,
            ),
          ),
      ],
    );
  }
}

class _Ratings extends StatelessWidget {
  const _Ratings({required this.ratings, required this.average});

  final Map<int, int> ratings;
  final double? average;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (average case final average?)
          Row(
            spacing: 8,
            children: [
              Icon(Icons.star_rounded, size: 32, color: colors.tertiary),
              AnimatedCounterText(
                value: average,
                fractionDigits: 1,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(
                child: Text(
                  "on average",
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        StatBarTable(
          items: [
            for (var stars = 5; stars >= 1; stars--)
              MapEntry("$stars", ratings[stars] ?? 0),
          ],
          labelWidth: 16,
          color: colors.tertiary,
        ),
      ],
    );
  }
}

class _Collecting extends StatelessWidget {
  const _Collecting({required this.filter, required this.stats});

  final LibraryFilter filter;
  final CollectionPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final CollectionPeriodStats(:previousValue) = stats;
    return StatsSection(
      title: "Collecting",
      hasPanel: false,
      child: Column(
        spacing: 8,
        children: [
          TrendPanel(
            total: stats.added,
            label: stats.added == 1 ? "comic added" : "comics added",
            unit: "added",
            change: _change(stats.added, stats.previousAdded),
            perDay: stats.addedPerDay,
            filter: filter,
          ),
          StatCardGrid(
            cards: [
              StatCard(
                icon: Icons.payments_outlined,
                value: "\$${NumberFormat("#,##0.00").format(stats.value)}",
                label: "Value added",
                color: colors.primary,
                change: previousValue == null
                    ? null
                    : stats.value - previousValue,
              ),
              StatCard(
                icon: Icons.auto_awesome_outlined,
                value: "${stats.newSeries}",
                label: "New series",
                color: colors.primary,
              ),
              StatCard(
                icon: Icons.shopping_bag_outlined,
                value: "${stats.pulls}",
                label: "Pulls",
                color: colors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The tops of the period, for what was read or for what was collected.
class _Rankings extends StatefulWidget {
  const _Rankings({required this.read, required this.collected});

  final PeriodRankings read;
  final PeriodRankings collected;

  @override
  State<_Rankings> createState() => _RankingsState();
}

class _RankingsState extends State<_Rankings> {
  bool _isRead = true;

  static bool _hasAny(PeriodRankings rankings) =>
      rankings.series.isNotEmpty || rankings.publishers.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final hasRead = _hasAny(widget.read);
    final hasCollected = _hasAny(widget.collected);
    if (!hasRead && !hasCollected) return const SizedBox.shrink();
    final isRead = hasRead && (_isRead || !hasCollected);
    return Column(
      children: [
        if (hasRead && hasCollected)
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: ConnectedButtonGroup(
              buttons: const [
                ConnectedButton(value: true, label: "Most read"),
                ConnectedButton(value: false, label: "Most collected"),
              ],
              selected: isRead,
              onSelected: (value) => setState(() => _isRead = value),
            ),
          ),
        RankingSections(rankings: isRead ? widget.read : widget.collected),
      ],
    );
  }
}

/// Figures that do not depend on the selected period.
class _WholeLibrary extends ConsumerWidget {
  const _WholeLibrary({required this.longestStreak});

  final int? longestStreak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final totals = ref.watch(collectionStatsProvider).value;
    final subscriptions = ref.watch(activeSubscriptionsCountProvider);
    if (totals == null) return const SizedBox.shrink();
    final known = totals.readCount + totals.unreadCount;
    final percent = known == 0 ? 0 : totals.readCount * 100 / known;

    return Column(
      children: [
        const _LibraryTitle(),
        StatCardGrid(
          cards: [
            StatCard(
              icon: Icons.inventory_2_outlined,
              value: "${totals.totalItems}",
              label: "Comics",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.account_balance_wallet_outlined,
              value: totals.totalValue,
              label: "Value",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.check_circle_outline,
              value: "${percent.toStringAsFixed(0)}%",
              label: "Read",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.menu_book_outlined,
              value: "${totals.unreadCount}",
              label: "To read",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.notifications_outlined,
              value: "$subscriptions",
              label: "Subscriptions",
              color: colors.primary,
            ),
            StatCard(
              icon: Icons.turned_in_not,
              value: "${totals.wishlistCount}",
              label: "Wishlist",
              color: colors.primary,
            ),
            if (longestStreak case final longest?)
              StatCard(
                icon: Icons.emoji_events_outlined,
                value: "$longest",
                label: "Longest streak",
                color: colors.primary,
              ),
          ],
        ),
        if (totals.byFormat.isNotEmpty)
          StatsSection(
            title: "Formats",
            child: StatBarTable(
              items: [
                for (final format in totals.byFormat)
                  MapEntry(
                    toBeginningOfSentenceCase(format.bookFormat.toLowerCase()),
                    format.count,
                  ),
              ],
              labelWidth: 64,
            ),
          ),
      ],
    );
  }
}

class _LibraryTitle extends StatelessWidget {
  const _LibraryTitle();

  @override
  Widget build(BuildContext context) => const SpacedPadding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: SectionHeader(title: "Your library"),
  );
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
