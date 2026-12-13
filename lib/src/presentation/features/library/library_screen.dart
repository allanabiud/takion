import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/collection_suggestions_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/random_reading_list_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_card.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(collectionStatsProvider).value;
    final listCount = ref.watch(localReadingListsProvider).value?.length;
    final readingList = ref.watch(randomReadingListProvider);

    void open(PageRouteInfo route) => context.pushRoute(route);

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 4,
          bottom: FloatingNavBar.bottomSpace(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LibrarySummary(stats),
            const SizedBox(height: 20),
            CompactListSection(
              items: [
                CompactListSectionItem(
                  icon: Icons.turned_in_not,
                  label: "Wishlist",
                  value: stats?.wishlistCount.toString(),
                  onTap: () => open(const WishlistRoute()),
                ),
                CompactListSectionItem(
                  icon: Icons.star_border_rounded,
                  label: "Unrated",
                  value: stats?.unratedCount.toString(),
                  onTap: () => open(const UnratedRoute()),
                ),
              ],
            ),
            const SizedBox(height: 20),
            CompactListSection(
              items: [
                CompactListSectionItem(
                  icon: Icons.list_alt_outlined,
                  label: "Reading lists",
                  value: listCount?.toString(),
                  onTap: () => open(const ReadingListsRoute()),
                ),
                CompactListSectionItem(
                  icon: Icons.favorite_border,
                  label: "Favorites",
                  onTap: () => open(const FavoritesRoute()),
                ),
                CompactListSectionItem(
                  icon: Icons.history,
                  label: "Reading history",
                  onTap: () => open(const ReadingHistoryRoute()),
                ),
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
              const SizedBox(height: 24),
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

class _LibrarySummary extends StatelessWidget {
  const _LibrarySummary(this.stats);

  final CollectionStats? stats;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats;
    final owned = stats?.totalQuantity;
    final read = stats?.readCount ?? 0;
    final total = read + (stats?.unreadCount ?? 0);
    return OverviewCard(
      main: OverviewItem(
        icon: Icons.inventory_2_outlined,
        label: "My comics",
        value: owned,
        onTap: () => context.pushRoute(const MyComicsRoute()),
      ),
      caption: switch (owned) {
        0 => "Comics you collect show up here",
        1 => "comic in your collection",
        _ => "comics in your collection",
      },
      parts: [
        OverviewItem(
          icon: Icons.menu_book_outlined,
          label: "Unread",
          value: stats?.unreadCount,
          onTap: () => context.pushRoute(const UnreadRoute()),
        ),
        OverviewItem(
          icon: Icons.bookmark_added_outlined,
          label: "Read",
          value: stats?.readCount,
          onTap: () => context.pushRoute(ReadRoute()),
        ),
      ],
      footer: OverviewProgress(
        label: "Stats",
        caption: total == 0
            ? "Nothing read yet"
            : "${(read / total * 100).round()}% read",
        value: total == 0 ? 0 : read / total,
        onTap: () => context.pushRoute(ReadRoute(showStats: true)),
      ),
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
  Widget build(BuildContext context) => Padding(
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
          : Padding(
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
