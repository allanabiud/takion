import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_grid.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
import "package:takion/src/presentation/features/series/widgets/series_grid.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Favorites"),
          bottom: const ConnectedTabBar(
            isScrollable: true,
            labels: [
              "Issues",
              "Series",
              "Characters",
              "Creators",
              "Reading lists",
            ],
          ),
        ),
        floatingActionButton: ScrollToTopFab(controller: _scrollController),
        body: TabBarView(
          children: [
            _FavoriteIssuesTab(controller: _scrollController),
            _FavoriteSeriesTab(controller: _scrollController),
            _FavoriteCharactersTab(controller: _scrollController),
            _FavoriteCreatorsTab(controller: _scrollController),
            _FavoriteReadingListsTab(controller: _scrollController),
          ],
        ),
      ),
    );
  }
}

class _FavoriteSeriesTab extends ConsumerWidget {
  const _FavoriteSeriesTab({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteSeriesFullListProvider);

    return favoritesAsync.when(
      data: (seriesList) {
        if (seriesList.isEmpty) {
          return const EmptyContentState(
            icon: Icons.favorite_border,
            message: "No favorite series.",
          );
        }

        const key = ListLayoutKeys.favoriteSeries;
        return CustomScrollView(
          controller: controller,
          slivers: [
            PinnedListHeader(
              child: ListHeader(
                count: seriesList.length,
                unit: "series",
                pluralUnit: "series",
                layoutKey: key,
              ),
            ),
            if (ref.watch(listAsCoversProvider(key)))
              SliverSeriesGrid(series: seriesList)
            else
              SliverList.builder(
                itemCount: seriesList.length,
                itemBuilder: (context, index) => SeriesListTile(
                  series: seriesList[index],
                  isFirst: index == 0,
                  isLast: index == seriesList.length - 1,
                ),
              ),
            const SliverSpacedPadding(padding: EdgeInsets.only(bottom: 8)),
          ],
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, stack) => AsyncStatePanel.error(
        errorMessage: "Failed to load favorite series",
        onRetry: () => ref.invalidate(favoriteSeriesListProvider),
      ),
    );
  }
}

class _FavoriteIssuesTab extends ConsumerWidget {
  const _FavoriteIssuesTab({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteIssuesFullListProvider);

    return favoritesAsync.when(
      data: (issuesList) {
        if (issuesList.isEmpty) {
          return const EmptyContentState(
            icon: Icons.favorite_border,
            message: "No favorite issues.",
          );
        }

        const key = ListLayoutKeys.favoriteIssues;
        return CustomScrollView(
          controller: controller,
          slivers: [
            PinnedListHeader(
              child: ListHeader(
                count: issuesList.length,
                unit: "issue",
                layoutKey: key,
              ),
            ),
            if (ref.watch(listAsCoversProvider(key)))
              SliverIssueGrid(issues: issuesList)
            else
              SliverList.builder(
                itemCount: issuesList.length,
                itemBuilder: (context, index) => IssueListTile(
                  issue: issuesList[index],
                  isFirst: index == 0,
                  isLast: index == issuesList.length - 1,
                ),
              ),
            const SliverSpacedPadding(padding: EdgeInsets.only(bottom: 8)),
          ],
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, stack) => AsyncStatePanel.error(
        errorMessage: "Failed to load favorite issues",
        onRetry: () => ref.invalidate(favoriteIssuesListProvider),
      ),
    );
  }
}

class _FavoriteReadingListsTab extends ConsumerWidget {
  const _FavoriteReadingListsTab({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteReadingListsFullListProvider);

    return favoritesAsync.when(
      data: (readingLists) {
        if (readingLists.isEmpty) {
          return const EmptyContentState(
            icon: Icons.favorite_border,
            message: "No favorite reading lists.",
          );
        }

        return ListView.builder(
          controller: controller,
          padding: context.spaced(const EdgeInsets.symmetric(vertical: 8)),
          itemCount: readingLists.length,
          itemBuilder: (context, index) {
            final list = readingLists[index];
            return ReadingListCard(
              list: list,
              isFirst: index == 0,
              isLast: index == readingLists.length - 1,
              onTap: () {
                context.pushRoute(ReadingListDetailsRoute(listId: list.id));
              },
            );
          },
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, stack) => AsyncStatePanel.error(
        errorMessage: "Failed to load favorite reading lists",
        onRetry: () => ref.invalidate(favoriteReadingListsListProvider),
      ),
    );
  }
}

class _FavoriteCreatorsTab extends ConsumerWidget {
  const _FavoriteCreatorsTab({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteCreatorsFullListProvider);

    return favoritesAsync.when(
      data: (creators) {
        if (creators.isEmpty) {
          return const EmptyContentState(
            icon: Icons.favorite_border,
            message: "No favorite creators.",
          );
        }

        return ListView.builder(
          controller: controller,
          padding: context.spaced(const EdgeInsets.symmetric(vertical: 8)),
          itemCount: creators.length,
          itemBuilder: (context, index) {
            final creator = creators[index];
            return PersonListTile(
              creatorId: creator.id,
              name: creator.name,
              isFirst: index == 0,
              isLast: index == creators.length - 1,
            );
          },
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, stack) => AsyncStatePanel.error(
        errorMessage: "Failed to load favorite creators",
        onRetry: () => ref.invalidate(favoriteCreatorsListProvider),
      ),
    );
  }
}

class _FavoriteCharactersTab extends ConsumerWidget {
  const _FavoriteCharactersTab({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteCharactersFullListProvider);

    return favoritesAsync.when(
      data: (characters) {
        if (characters.isEmpty) {
          return const EmptyContentState(
            icon: Icons.favorite_border,
            message: "No favorite characters.",
          );
        }

        return ListView.builder(
          controller: controller,
          padding: context.spaced(const EdgeInsets.symmetric(vertical: 8)),
          itemCount: characters.length,
          itemBuilder: (context, index) {
            final character = characters[index];
            return PersonListTile(
              characterId: character.id,
              name: character.name,
              isFirst: index == 0,
              isLast: index == characters.length - 1,
            );
          },
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, stack) => AsyncStatePanel.error(
        errorMessage: "Failed to load favorite characters",
        onRetry: () => ref.invalidate(favoriteCharactersListProvider),
      ),
    );
  }
}
