import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/home/main_screen.dart";
import "package:takion/src/presentation/features/home/providers/home_trending_provider.dart";
import "package:takion/src/presentation/features/home/widgets/continue_reading_cards.dart";
import "package:takion/src/presentation/features/home/widgets/trending_carousel.dart";
import "package:takion/src/presentation/features/library/providers/continue_reading_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

@RoutePage()
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trending = ref.watch(homeTrendingProvider);
    final continueReading = ref.watch(continueReadingSuggestionsProvider);
    final thisWeek = weekStart(DateTime.now());
    final nextWeek = DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7);

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: FloatingNavBar.bottomSpace(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SearchPill(),
            const SizedBox(height: 18),
            trending.when(
              skipLoadingOnReload: true,
              data: (entries) => entries.isEmpty
                  ? const _Note("No trending comics this week.")
                  : TrendingCarousel(entries: entries),
              loading: () => const TrendingCarousel.loading(),
              error: (_, _) =>
                  const _Note("Trending comics could not be loaded."),
            ),
            if (continueReading.value case final suggestions?
                when suggestions.isNotEmpty) ...[
              const SizedBox(height: 24),
              _Header(
                title: "Continue reading",
                onViewAll: () =>
                    context.pushRoute(const ContinueReadingRoute()),
              ),
              ContinueReadingCards(suggestions: suggestions),
            ],
            const SizedBox(height: 24),
            _WeekSection(
              title: "Out this week",
              emptyMessage: "No new releases this week.",
              week: thisWeek,
            ),
            const SizedBox(height: 24),
            const _Header(title: "Browse Metron"),
            const _BrowseRow(),
            const SizedBox(height: 24),
            _WeekSection(
              title: "Next week",
              emptyMessage: "No releases announced for next week.",
              week: nextWeek,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, this.subtitle, this.onViewAll});

  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: SectionHeader(
      title: title,
      subtitle: subtitle,
      onViewAll: onViewAll,
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Text(text),
  );
}

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () =>
              context.findAncestorStateOfType<MainScreenState>()?.openSearch(),
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Icon(Icons.search, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Search comics",
                    style: theme.textTheme.bodyLarge?.copyWith(color: color),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: "Scan barcode",
                  icon: const Icon(LucideIcons.scanBarcode),
                  color: theme.colorScheme.primary,
                  onPressed: () =>
                      context.pushRoute(const BarcodeScannerRoute()),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The comics of one week, with the user's pulls first.
class _WeekSection extends ConsumerWidget {
  const _WeekSection({
    required this.title,
    required this.emptyMessage,
    required this.week,
  });

  final String title;
  final String emptyMessage;
  final DateTime week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = ref.watch(weeklyReleasesProvider(week));
    final pullIds = {
      for (final issue
          in ref.watch(pullsIssuesForWeekProvider(week)).value ??
              const <IssueList>[])
        ?issue.id,
    };
    final wednesday = DateFormatter.weekdayDate(
      DateTime(week.year, week.month, week.day + 3),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          title: title,
          subtitle: switch (pullIds.length) {
            0 => wednesday,
            1 => "$wednesday, 1 of your pulls",
            final count => "$wednesday, $count of your pulls",
          },
          onViewAll: () {
            ref.read(selectedWeekProvider.notifier).setDate(week);
            context.pushRoute(const WeeklyReleasesRoute());
          },
        ),
        releases.when(
          skipLoadingOnReload: true,
          data: (issues) => issues.isEmpty
              ? _Note(emptyMessage)
              : IssueStrip(
                  issues: [
                    for (final issue in issues)
                      if (pullIds.contains(issue.id)) issue,
                    for (final issue in issues)
                      if (!pullIds.contains(issue.id)) issue,
                  ],
                ),
          loading: () => const IssueStrip.loading(),
          error: (_, _) => const _Note("Releases could not be loaded."),
        ),
      ],
    );
  }
}

class _BrowseRow extends StatelessWidget {
  const _BrowseRow();

  static const List<(IconData, String, PageRouteInfo)> _pages = [
    (Icons.list_alt_rounded, "Reading lists", BrowseReadingListsRoute()),
    (Icons.business_outlined, "Publishers", PublisherBrowseRoute()),
    (Icons.people_outline, "Characters", CharacterBrowseRoute()),
    (Icons.collections_bookmark_outlined, "Series", SeriesBrowseRoute()),
    (Icons.auto_stories_outlined, "Story arcs", ArcBrowseRoute()),
    (Icons.groups_outlined, "Teams", TeamBrowseRoute()),
    (Icons.brush_outlined, "Creators", CreatorBrowseRoute()),
    (Icons.language, "Universes", UniverseBrowseRoute()),
    (Icons.local_offer_outlined, "Imprints", ImprintBrowseRoute()),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 3,
        children: [
          for (final (i, (icon, label, route)) in _pages.indexed)
            Material(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.horizontal(
                left: i == 0 ? outer : inner,
                right: i == _pages.length - 1 ? outer : inner,
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.pushRoute(route),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      spacing: 8,
                      children: [
                        Icon(
                          icon,
                          size: 20,
                          color: colors.onSecondaryContainer,
                        ),
                        Text(
                          label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
