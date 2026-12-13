import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/create_or_import_local_reading_list_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

enum _MyListsFilter {
  all("All"),
  custom("Custom"),
  followed("Followed");

  const _MyListsFilter(this.label);

  final String label;

  bool matches(LocalReadingList list) => switch (this) {
    all => true,
    custom => !list.isMetronImported,
    followed => list.isMetronImported,
  };
}

@RoutePage()
class ReadingListsScreen extends ConsumerStatefulWidget {
  const ReadingListsScreen({super.key});

  @override
  ConsumerState<ReadingListsScreen> createState() => _ReadingListsScreenState();
}

class _ReadingListsScreenState extends ConsumerState<ReadingListsScreen>
    with SingleTickerProviderStateMixin {
  late final _tabController = TabController(
    length: _MyListsFilter.values.length,
    vsync: this,
  );
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Opens the new list, which still has to be filled.
  Future<void> _create() async {
    final list = await CreateOrImportLocalReadingListSheet.show(context);
    if (list == null || !mounted) return;
    await context.pushRoute(ReadingListDetailsRoute(listId: list.id));
  }

  @override
  Widget build(BuildContext context) {
    final listsAsync = ref.watch(localReadingListsProvider);

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: "Search my lists",
                  border: InputBorder.none,
                  isDense: true,
                  filled: false,
                  suffixIcon: IconButton(
                    tooltip: "Close search",
                    iconSize: 28,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() {
                        _isSearching = false;
                        _searchController.clear();
                      });
                    },
                  ),
                ),
              )
            : const Text("Reading lists"),
        bottom: ConnectedTabBar(
          controller: _tabController,
          labels: [for (final filter in _MyListsFilter.values) filter.label],
        ),
        actions: [
          if (_isSearching)
            const SizedBox.shrink()
          else
            IconButton(
              tooltip: "Search my lists",
              onPressed: () => setState(() => _isSearching = true),
              icon: const Icon(Icons.search),
            ),
        ],
      ),
      body: listsAsync.when(
        skipLoadingOnReload: true,
        data: (lists) => TabBarView(
          controller: _tabController,
          children: [
            for (final filter in _MyListsFilter.values)
              _buildPage(context, lists, filter),
          ],
        ),
        loading: () => const RowsSkeleton(),
        error: (error, _) => AsyncStatePanel.error(
          errorMessage: TakionAlerts.cleanError(
            error,
            fallback: "Could not load your reading lists",
          ),
          onRetry: () => ref.invalidate(localReadingListsProvider),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: "New reading list",
        onPressed: _create,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildPage(
    BuildContext context,
    List<LocalReadingList> lists,
    _MyListsFilter filter,
  ) {
    final query = _isSearching
        ? _searchController.text.toLowerCase().trim()
        : "";
    final filtered = [
      for (final list in lists)
        if (filter.matches(list) &&
            (query.isEmpty ||
                list.title.toLowerCase().contains(query) ||
                list.description.toLowerCase().contains(query)))
          list,
    ];

    void discover() => context.pushRoute(const BrowseReadingListsRoute());

    if (filtered.isEmpty) {
      if (query.isNotEmpty) {
        return EmptyContentState(
          icon: Icons.search_off,
          message: 'No reading lists found for "$query"',
        );
      }
      return switch (filter) {
        _MyListsFilter.all => EmptyContentState(
          icon: Icons.list_alt_outlined,
          message: "No reading lists yet.",
          actionLabel: "Discover",
          onAction: discover,
          secondaryActionLabel: "Create list",
          onSecondaryAction: _create,
        ),
        _MyListsFilter.custom => EmptyContentState(
          icon: Icons.list_alt_outlined,
          message: "No lists of your own yet.",
          actionLabel: "Create list",
          onAction: _create,
        ),
        _MyListsFilter.followed => EmptyContentState(
          icon: Icons.explore_outlined,
          message: "Reading lists and story arcs you follow show up here.",
          actionLabel: "Discover",
          onAction: discover,
        ),
      };
    }

    return ListView.builder(
      key: PageStorageKey(filter),
      padding: const EdgeInsets.only(top: 4, bottom: 88),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final list = filtered[index];
        return ReadingListCard(
          list: list,
          isFirst: index == 0,
          isLast: index == filtered.length - 1,
          onTap: () =>
              context.pushRoute(ReadingListDetailsRoute(listId: list.id)),
        );
      },
    );
  }
}
