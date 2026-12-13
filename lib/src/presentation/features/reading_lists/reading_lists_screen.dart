import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/create_or_import_local_reading_list_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_card.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

enum _MyListsFilter { all, custom, followed }

@RoutePage()
class ReadingListsScreen extends ConsumerStatefulWidget {
  const ReadingListsScreen({super.key});

  @override
  ConsumerState<ReadingListsScreen> createState() => _ReadingListsScreenState();
}

class _ReadingListsScreenState extends ConsumerState<ReadingListsScreen> {
  bool _isSearching = false;
  _MyListsFilter _myListsFilter = _MyListsFilter.all;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
                  hintText: "Search my lists...",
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
      body: _buildListsBody(context, listsAsync),
      floatingActionButton: FloatingActionButton(
        tooltip: "New reading list",
        onPressed: () => CreateOrImportLocalReadingListSheet.show(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildListsBody(
    BuildContext context,
    AsyncValue<List<LocalReadingList>> listsAsync,
  ) {
    return listsAsync.when(
      data: (lists) {
        final query = _searchController.text.toLowerCase().trim();
        final matchQuery = _isSearching && query.isNotEmpty
            ? (LocalReadingList l) =>
                  l.title.toLowerCase().contains(query) ||
                  l.description.toLowerCase().contains(query)
            : (LocalReadingList l) => true;

        final filtered = lists.where((l) {
          if (!matchQuery(l)) return false;
          return switch (_myListsFilter) {
            _MyListsFilter.all => true,
            _MyListsFilter.custom => !l.isMetronImported,
            _MyListsFilter.followed => l.isMetronImported,
          };
        }).toList();

        final Widget content;
        if (lists.isEmpty) {
          content = EmptyContentState(
            icon: Icons.list_alt_outlined,
            message: "No reading lists yet.",
            actionLabel: "Discover",
            onAction: () {
              context.pushRoute(const BrowseReadingListsRoute());
            },
          );
        } else if (filtered.isEmpty) {
          if (_isSearching) {
            content = EmptyContentState(
              icon: Icons.search_off,
              message: 'No reading lists found for "$query"',
            );
          } else if (_myListsFilter == _MyListsFilter.custom) {
            content = EmptyContentState(
              icon: Icons.list_alt_outlined,
              message: "No custom reading lists created.",
              actionLabel: "Create list",
              onAction: () {
                CreateOrImportLocalReadingListSheet.show(context);
              },
            );
          } else if (_myListsFilter == _MyListsFilter.followed) {
            content = EmptyContentState(
              icon: Icons.explore_outlined,
              message: "No Metron reading lists followed yet.",
              actionLabel: "Discover",
              onAction: () {
                context.pushRoute(const BrowseReadingListsRoute());
              },
            );
          } else {
            content = const EmptyContentState(
              icon: Icons.list_alt_outlined,
              message: "No reading lists found.",
            );
          }
        } else {
          content = ListView.builder(
            padding: const EdgeInsets.only(bottom: 80),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final list = filtered[index];
              return ReadingListCard(
                list: list,
                isFirst: index == 0,
                isLast: index == filtered.length - 1,
                onTap: () {
                  context.pushRoute(ReadingListDetailsRoute(listId: list.id));
                },
              );
            },
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ConnectedButtonGroup(
                buttons: const [
                  ConnectedButton(value: _MyListsFilter.all, label: "All"),
                  ConnectedButton(
                    value: _MyListsFilter.custom,
                    label: "Custom",
                  ),
                  ConnectedButton(
                    value: _MyListsFilter.followed,
                    label: "Followed",
                  ),
                ],
                selected: _myListsFilter,
                onSelected: (v) => setState(() => _myListsFilter = v),
              ),
            ),
            Expanded(child: content),
          ],
        );
      },
      loading: () => const RowsSkeleton(),
      error: (error, _) => AsyncStatePanel.error(
        errorMessage: TakionAlerts.cleanError(
          error,
          fallback: "Could not load your reading lists",
        ),
        onRetry: () => ref.invalidate(localReadingListsProvider),
      ),
    );
  }
}
