import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/home/providers/home_sections_provider.dart";
import "package:takion/src/presentation/features/home/providers/home_trending_provider.dart";
import "package:takion/src/presentation/features/home/providers/home_wishlist_provider.dart";
import "package:takion/src/presentation/features/home/widgets/continue_reading_cards.dart";
import "package:takion/src/presentation/features/home/widgets/home_customize_sheet.dart";
import "package:takion/src/presentation/features/home/widgets/trending_carousel.dart";
import "package:takion/src/presentation/features/library/providers/because_you_pulled_provider.dart";
import "package:takion/src/presentation/features/library/providers/continue_reading_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/library/widgets/reading_week.dart";
import "package:takion/src/presentation/features/reading_lists/providers/random_reading_list_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(homeSectionsProvider).value;
    // Read from storage in an instant.
    if (settings == null) return const Scaffold();

    final sections = [
      for (final (:section, :isShown) in settings)
        if (isShown)
          if (_buildSection(context, ref, section) case final child?)
            KeyedSubtree(key: ValueKey(section), child: child),
    ];

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 4,
          bottom: FloatingDock.bottomSpace(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.of(context).size(24),
          children: [
            ...sections,
            Center(
              child: FilledButton.tonalIcon(
                onPressed: () => showHomeCustomizeSheet(context),
                icon: const Icon(Icons.tune),
                label: const Text("Customize home"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Null for a section that has nothing to show.
  Widget? _buildSection(
    BuildContext context,
    WidgetRef ref,
    HomeSection section,
  ) {
    final thisWeek = weekStart(DateTime.now());
    switch (section) {
      case HomeSection.trending:
        return ref
            .watch(homeTrendingProvider)
            .when(
              skipLoadingOnReload: true,
              data: (entries) => entries.isEmpty
                  ? const _Note("No trending comics this week.")
                  : TrendingCarousel(entries: entries),
              loading: () => const TrendingCarousel.loading(),
              error: (_, _) =>
                  const _Note("Trending comics could not be loaded."),
            );
      case HomeSection.continueReading:
        final suggestions = ref.watch(continueReadingSuggestionsProvider).value;
        if (suggestions == null || suggestions.isEmpty) return null;
        return _Section(
          title: section.title,
          onViewAll: () => context.pushRoute(const ContinueReadingRoute()),
          child: ContinueReadingCards(suggestions: suggestions),
        );
      case HomeSection.readingWeek:
        return _Section(
          title: section.title,
          onViewAll: () => context.pushRoute(const StatsRoute()),
          child: SpacedPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ReadingWeek(
              onTap: () => context.pushRoute(const StatsRoute()),
            ),
          ),
        );
      case HomeSection.thisWeek:
        return _WeekSection(
          title: section.title,
          emptyMessage: "No new releases this week.",
          week: thisWeek,
        );
      case HomeSection.suggestions:
        final issues = ref.watch(becauseYouPulledIssuesProvider).value;
        if (issues == null || issues.isEmpty) return null;
        return _Section(
          title: section.title,
          subtitle: "Out this week, close to what you pulled",
          child: IssueStrip(issues: issues),
        );
      case HomeSection.browse:
        return _Section(title: section.title, child: const _BrowseRow());
      case HomeSection.wishlist:
        final issues = ref.watch(homeWishlistProvider).value;
        if (issues == null || issues.isEmpty) return null;
        return _Section(
          title: section.title,
          subtitle: "In shops now",
          onViewAll: () => context.pushRoute(const WishlistRoute()),
          child: IssueStrip(issues: issues),
        );
      case HomeSection.nextWeek:
        return _WeekSection(
          title: section.title,
          emptyMessage: "No releases announced for next week.",
          week: DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7),
        );
      case HomeSection.readingList:
        final list = ref.watch(randomReadingListProvider);
        if (list == null) return null;
        return _Section(
          title: section.title,
          onViewAll: () => context.pushRoute(const ReadingListsRoute()),
          child: ReadingListCard(
            list: list,
            onTap: () =>
                context.pushRoute(ReadingListDetailsRoute(listId: list.id)),
          ),
        );
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
    this.onViewAll,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Header(title: title, subtitle: subtitle, onViewAll: onViewAll),
      child,
    ],
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.title, this.subtitle, this.onViewAll});

  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) => SpacedPadding(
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
  Widget build(BuildContext context) => SpacedPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Text(text),
  );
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
      padding: context.spaced(const EdgeInsets.symmetric(horizontal: 16)),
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
                  constraints: BoxConstraints(
                    minHeight: AppSpacing.of(context).cover(48),
                  ),
                  child: SpacedPadding(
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
