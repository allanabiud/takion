import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/widgets/library_charts.dart";
import "package:takion/src/presentation/features/library/widgets/period_stats_sections.dart";
import "package:takion/src/presentation/features/library/widgets/stat_card.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";

class MyComicsStatsTab extends ConsumerStatefulWidget {
  const MyComicsStatsTab({super.key});

  @override
  ConsumerState<MyComicsStatsTab> createState() => _MyComicsStatsTabState();
}

class _MyComicsStatsTabState extends ConsumerState<MyComicsStatsTab>
    with AutomaticKeepAliveClientMixin {
  LibraryFilter _filter = LibraryFilter.month;

  /// What is on screen. It stays until the next period has loaded, so that
  /// values animate to their new ones.
  (LibraryFilter, CollectionPeriodStats)? _shown;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final statsAsync = ref.watch(collectionPeriodStatsProvider(_filter));
    if (statsAsync.value case final stats?) _shown = (_filter, stats);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(remoteCollectionStatsProvider);
        ref.invalidate(collectionPeriodStatsProvider);
        await ref.read(collectionPeriodStatsProvider(_filter).future);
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
              _PeriodCollection(filter: filter, stats: stats)
            else if (statsAsync.hasError)
              const EmptyContentState(
                icon: Icons.error_outline,
                message: "Could not load your collection stats.",
              )
            else
              const PeriodStatsSkeleton(),
            const _CollectionTotals(),
          ],
        ),
      ),
    );
  }
}

class _PeriodCollection extends StatelessWidget {
  const _PeriodCollection({required this.filter, required this.stats});

  final LibraryFilter filter;
  final CollectionPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final CollectionPeriodStats(:previousAdded, :previousValue) = stats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatCardGrid(
          cards: [
            StatCard(
              icon: Icons.library_add_outlined,
              value: "${stats.added}",
              label: "Comics added",
              color: colors.primary,
              change: previousAdded == null
                  ? null
                  : stats.added - previousAdded,
            ),
            StatCard(
              icon: Icons.payments_outlined,
              value: "\$${NumberFormat("#,##0.00").format(stats.value)}",
              label: "Value added",
              color: colors.secondary,
              change: previousValue == null
                  ? null
                  : stats.value - previousValue,
            ),
            StatCard(
              icon: Icons.auto_awesome_outlined,
              value: "${stats.newSeries}",
              label: "New series",
              color: colors.tertiary,
            ),
            StatCard(
              icon: Icons.shopping_bag_outlined,
              value: "${stats.pulls}",
              label: "Pulls",
              color: colors.primary,
            ),
          ],
        ),
        PeriodComparisonNote(filter: filter),
        TrendSection(
          title: "Comics added",
          unit: "added",
          perDay: stats.addedPerDay,
          filter: filter,
        ),
        RankingSections(rankings: stats.rankings),
      ],
    );
  }
}

/// Figures that do not depend on the selected period.
class _CollectionTotals extends ConsumerWidget {
  const _CollectionTotals();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final totals = ref.watch(collectionStatsProvider).value;
    final subscriptions = ref.watch(activeSubscriptionsCountProvider);
    if (totals == null) return const SizedBox.shrink();

    return Column(
      children: [
        StatsSection(
          title: "Whole collection",
          padded: false,
          child: StatCardGrid(
            cards: [
              StatCard(
                icon: Icons.inventory_2,
                value: "${totals.totalItems}",
                label: "Comics",
                color: colors.primary,
              ),
              StatCard(
                icon: Icons.account_balance_wallet_outlined,
                value: totals.totalValue,
                label: "Value",
                color: colors.secondary,
              ),
              StatCard(
                icon: Icons.notifications_outlined,
                value: "$subscriptions",
                label: "Subscriptions",
                color: colors.tertiary,
              ),
              StatCard(
                icon: Icons.favorite_border,
                value: "${totals.wishlistCount}",
                label: "Wishlist",
                color: colors.primary,
              ),
            ],
          ),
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
