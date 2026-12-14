import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/library/widgets/trend_bar_chart.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";
import "package:takion/src/presentation/features/library/widgets/library_charts.dart";
import "package:takion/src/presentation/features/library/widgets/stat_card.dart";
import "package:takion/src/presentation/features/library/widgets/top_entity_tile.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

const _sectionGap = 24.0;

class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final LibraryFilter selected;
  final ValueChanged<LibraryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SpacedPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConnectedButtonGroup(
        buttons: [
          for (final filter in LibraryFilter.values)
            ConnectedButton(value: filter, label: filter.label),
        ],
        selected: selected,
        onSelected: onSelected,
      ),
    );
  }
}

/// Explains the arrows on the cards above it.
class PeriodComparisonNote extends StatelessWidget {
  const PeriodComparisonNote({super.key, required this.filter});

  final LibraryFilter filter;

  @override
  Widget build(BuildContext context) {
    if (filter == LibraryFilter.allTime) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return SpacedPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        "Arrows compare with the same point last ${filter.name}.",
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A titled block with the space that separates it from the one above.
class StatsSection extends StatelessWidget {
  const StatsSection({
    super.key,
    required this.title,
    required this.child,
    this.onViewAll,
    this.hasPanel = true,
  });

  final String title;
  final Widget child;
  final VoidCallback? onViewAll;

  /// Whether to put [child] on a surface.
  final bool hasPanel;

  @override
  Widget build(BuildContext context) {
    return SpacedPadding(
      padding: const EdgeInsets.only(top: _sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpacedPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionHeader(title: title, onViewAll: onViewAll),
          ),
          const VGap(12),
          if (hasPanel)
            SpacedPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: StatsPanel(child: child),
            )
          else
            child,
        ],
      ),
    );
  }
}

/// The surface behind a chart or table.
class StatsPanel extends StatelessWidget {
  const StatsPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppRadius.group),
    ),
    child: SpacedPadding(padding: const EdgeInsets.all(16), child: child),
  );
}

/// The main number of a section, with how it spread over the period.
class TrendPanel extends StatelessWidget {
  const TrendPanel({
    super.key,
    required this.total,
    required this.label,
    required this.unit,
    required this.perDay,
    required this.filter,
    this.change,
  });

  final int total;
  final String label;
  final String unit;
  final int? change;
  final Map<DateTime, int> perDay;
  final LibraryFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = this.change ?? 0;
    return SpacedPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: StatsPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AnimatedCounterText(
                  value: total,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (change != 0) StatChange(change),
              ],
            ),
            const VGap(8),
            TrendBarChart(
              data: buildTrend(perDay, filter, DateTime.now()),
              unit: unit,
            ),
          ],
        ),
      ),
    );
  }
}

/// The top publishers, series, characters and creators, without the empty
/// ones. Characters and creators are only known for issues whose details have
/// been opened.
class RankingSections extends StatelessWidget {
  const RankingSections({super.key, required this.rankings});

  final PeriodRankings rankings;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final characters = _toStats(rankings.characters);
    final creators = _toStats(rankings.creators);
    return Column(
      children: [
        if (rankings.series.isNotEmpty)
          StatsSection(title: "Top series", child: _bars(rankings.series)),
        if (rankings.publishers.isNotEmpty)
          StatsSection(
            title: "Top publishers",
            child: _bars(rankings.publishers),
          ),
        if (characters.isNotEmpty)
          _entities(
            title: "Top characters",
            stats: characters,
            isCharacter: true,
            onViewAll: () =>
                context.pushRoute(TopCharactersRoute(characters: characters)),
          ),
        if (creators.isNotEmpty)
          _entities(
            title: "Top creators",
            stats: creators,
            isCharacter: false,
            onViewAll: () =>
                context.pushRoute(TopCreatorsRoute(creators: creators)),
          ),
      ],
    );
  }

  static List<EntityStat> _toStats(List<RankedEntity> entities) => [
    for (final entity in entities)
      EntityStat(id: entity.id, name: entity.name, count: entity.count),
  ];

  Widget _bars(List<RankedEntity> entities) => StatBarTable(
    items: [
      for (final entity in entities.take(_shown))
        MapEntry(entity.name, entity.count),
    ],
  );

  Widget _entities({
    required String title,
    required List<EntityStat> stats,
    required bool isCharacter,
    required VoidCallback onViewAll,
  }) {
    final top = stats.take(_shown).toList();
    return StatsSection(
      title: title,
      onViewAll: stats.length > _shown ? onViewAll : null,
      hasPanel: false,
      child: Column(
        children: [
          for (final (index, entity) in top.indexed)
            TopEntityTile(
              key: ValueKey(entity.id),
              index: index,
              entity: entity,
              isCharacter: isCharacter,
              isLast: index == top.length - 1,
            ),
        ],
      ),
    );
  }
}

class PeriodStatsSkeleton extends StatelessWidget {
  const PeriodStatsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const card = Expanded(child: SkeletonBox(height: 84, borderRadius: 22));
    return const SpacedPadding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: ShimmerWidget(
        child: Column(
          spacing: 8,
          children: [
            SkeletonBox(height: 250, borderRadius: 22),
            Row(spacing: 8, children: [card, card]),
            Row(spacing: 8, children: [card, card]),
          ],
        ),
      ),
    );
  }
}
