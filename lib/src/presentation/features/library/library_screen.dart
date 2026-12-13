import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/collection_suggestions_provider.dart";
import "package:takion/src/presentation/features/library/providers/shelf_covers_provider.dart";
import "package:takion/src/presentation/features/library/widgets/read_split.dart";
import "package:takion/src/presentation/features/library/widgets/reading_week.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/random_reading_list_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_card.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_cover.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(collectionStatsProvider).value;
    final readingLists = ref.watch(localReadingListsProvider).value;
    final readingList = ref.watch(randomReadingListProvider);
    List<String> covers(Shelf shelf) =>
        ref.watch(shelfCoversProvider(shelf)).value ?? const [];

    final hasNoWishesOrRatings =
        stats != null && stats.wishlistCount == 0 && stats.unratedCount == 0;
    final hasNoFavoritesOrLists =
        ref.watch(shelfCoversProvider(Shelf.favorites)).value?.isEmpty ==
            true &&
        readingLists?.isEmpty == true;

    void open(PageRouteInfo route) => context.pushRoute(route);

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 4,
          bottom: FloatingDock.bottomSpace(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileGroup(
              rows: [
                [
                  (corners) => ShelfTile(
                    icon: Icons.inventory_2_outlined,
                    label: "My comics",
                    count: stats?.totalQuantity,
                    covers: covers(Shelf.collected),
                    places: stats?.totalQuantity == 0 ? 0 : 5,
                    corners: corners,
                    onTap: () => open(const MyComicsRoute()),
                  ),
                ],
                [
                  (corners) => ReadSplit(
                    read: stats?.readCount ?? 0,
                    unread: stats?.unreadCount ?? 0,
                    readCover: covers(Shelf.read).firstOrNull,
                    unreadCover: covers(Shelf.unread).firstOrNull,
                    corners: corners,
                    onRead: () => open(const ReadRoute()),
                    onUnread: () => open(const UnreadRoute()),
                  ),
                ],
              ],
            ),
            const VGap(16),
            TileGroup(
              rows: [
                [
                  (corners) => ShelfTile(
                    icon: Icons.turned_in_not,
                    label: "Wishlist",
                    count: stats?.wishlistCount,
                    covers: covers(Shelf.wishlist),
                    places: hasNoWishesOrRatings ? 0 : 3,
                    corners: corners,
                    onTap: () => open(const WishlistRoute()),
                  ),
                  (corners) => ShelfTile(
                    icon: Icons.star_border_rounded,
                    label: "Unrated",
                    count: stats?.unratedCount,
                    covers: covers(Shelf.unrated),
                    places: hasNoWishesOrRatings ? 0 : 3,
                    corners: corners,
                    onTap: () => open(const UnratedRoute()),
                  ),
                ],
                [
                  (corners) => ShelfTile(
                    icon: Icons.favorite_border,
                    label: "Favorites",
                    covers: covers(Shelf.favorites),
                    places: hasNoFavoritesOrLists ? 0 : 3,
                    corners: corners,
                    onTap: () => open(const FavoritesRoute()),
                  ),
                  (corners) => _ReadingListsTile(
                    lists: readingLists,
                    places: hasNoFavoritesOrLists ? 0 : 3,
                    corners: corners,
                    onTap: () => open(const ReadingListsRoute()),
                  ),
                ],
              ],
            ),
            const VGap(16),
            TileGroup(
              rows: [
                [
                  (corners) => ReadingWeek(
                    title: "Stats",
                    corners: corners,
                    onTap: () => open(const StatsRoute()),
                  ),
                ],
                [
                  (corners) => PageLinkTile(
                    icon: Icons.history,
                    label: "Reading history",
                    corners: corners,
                    onTap: () => open(const ReadingHistoryRoute()),
                  ),
                ],
              ],
            ),
            _IssueSuggestion(
              title: "Read next",
              subtitle: "From your unread comics",
              provider: readingSuggestionIssueProvider,
              onShuffle: () =>
                  ref.read(readNextStepProvider.notifier).showAnother(),
            ),
            if (readingList != null) ...[
              const VGap(24),
              const _SuggestionHeader(
                title: "Reading list to continue",
                subtitle: "Pick up where you left off",
              ),
              ReadingListCard(
                list: readingList,
                onTap: () =>
                    open(ReadingListDetailsRoute(listId: readingList.id)),
              ),
            ],
            _IssueSuggestion(
              title: "Rate this one",
              subtitle: "You read it. What did you think?",
              provider: rateSuggestionIssueProvider,
              onShuffle: () => ref.invalidate(rateSuggestionProvider),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the covers of the first lists.
class _ReadingListsTile extends ConsumerWidget {
  const _ReadingListsTile({
    required this.lists,
    required this.places,
    required this.corners,
    required this.onTap,
  });

  final List<LocalReadingList>? lists;
  final int places;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firstItems = [
      for (final list in lists ?? const <LocalReadingList>[])
        ?list.items.firstOrNull,
    ].take(3);
    return ShelfTile(
      icon: Icons.list_alt_outlined,
      label: "Lists",
      places: places,
      count: lists?.length,
      covers: [for (final item in firstItems) ?readingListItemCover(ref, item)],
      corners: corners,
      onTap: onTap,
    );
  }
}

class _SuggestionHeader extends StatelessWidget {
  const _SuggestionHeader({
    required this.title,
    required this.subtitle,
    this.onShuffle,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) => SpacedPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
    child: Row(
      children: [
        Expanded(
          child: SectionHeader(title: title, subtitle: subtitle),
        ),
        if (onShuffle != null)
          IconButton.filledTonal(
            tooltip: "Show another",
            icon: const Icon(Icons.shuffle),
            onPressed: onShuffle,
          ),
      ],
    ),
  );
}

class _IssueSuggestion extends ConsumerWidget {
  const _IssueSuggestion({
    required this.title,
    required this.subtitle,
    required this.provider,
    required this.onShuffle,
  });

  final String title;
  final String subtitle;
  final FutureProvider<SuggestionIssueTileData?> provider;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The last one stays until the next has loaded.
    final suggestion = ref.watch(provider).value;
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.standardDuration),
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: suggestion == null
          ? const SizedBox(width: double.infinity)
          : SpacedPadding(
              padding: const EdgeInsets.only(top: 24),
              child: Column(
                children: [
                  _SuggestionHeader(
                    title: title,
                    subtitle: subtitle,
                    onShuffle: onShuffle,
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.of(context, AppMotion.fadeDuration),
                    child: IssueListTile(
                      key: ValueKey(suggestion.issue.id),
                      issue: suggestion.issue,
                      isFirst: true,
                      isLast: true,
                      isCollected: suggestion.isCollected,
                      isRead: suggestion.isRead,
                      rating: suggestion.rating,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
