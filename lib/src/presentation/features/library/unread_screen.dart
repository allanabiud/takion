import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/features/library/providers/shelf_series_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_grid.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class UnreadScreen extends ConsumerStatefulWidget {
  const UnreadScreen({super.key});

  @override
  ConsumerState<UnreadScreen> createState() => _UnreadScreenState();
}

class _UnreadScreenState extends ConsumerState<UnreadScreen> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;
  String _debouncedSearchQuery = "";
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() {
          _debouncedSearchQuery = query;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(SortPreferenceContext.libraryUnread),
    );
    final viewAsync = ref.watch(
      shelfSeriesViewProvider((
        shelf: Shelf.unread,
        query: _isSearching ? _debouncedSearchQuery : "",
      )),
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: _isSearching ? 0 : null,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: "Search series...",
                  border: InputBorder.none,
                  isDense: true,
                  filled: false,
                  suffixIcon: IconButton(
                    tooltip: "Close search",
                    iconSize: 28,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchDebounceTimer?.cancel();
                      setState(() {
                        _isSearching = false;
                        _debouncedSearchQuery = "";
                        _searchController.clear();
                      });
                    },
                  ),
                ),
              )
            : const Text("Unread comics"),
        actions: _isSearching
            ? null
            : [
                IconButton(
                  tooltip: "Search",
                  onPressed: () => setState(() => _isSearching = true),
                  icon: const Icon(Icons.search),
                ),
              ],
      ),
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      body: viewAsync.when(
        skipLoadingOnReload: true,
        loading: () => const RowsSkeleton(),
        error: (error, _) => const AsyncStatePanel.error(
          errorMessage: "Failed to load unread series",
        ),
        data: (view) {
          final filtered = view.series;
          if (filtered.isEmpty) {
            return ExpressiveRefreshIndicator(
              onRefresh: () async =>
                  ref.invalidate(shelfSeriesProvider(Shelf.unread)),
              child: const CustomScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyContentState(
                      icon: Icons.check_circle_outline,
                      message: "No unread comics in your collection.",
                    ),
                  ),
                ],
              ),
            );
          }

          return ExpressiveRefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(shelfSeriesProvider(Shelf.unread)),
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                PinnedListHeader(
                  child: ListHeader(
                    count: filtered.length,
                    unit: "series",
                    pluralUnit: "series",
                    enabled: true,
                    sortLabel: contentSortLabel(sortOption),
                    onSortTap: () => showSortBottomSheet(
                      context,
                      ref,
                      SortPreferenceContext.libraryUnread,
                      contentSortLabel,
                    ),
                    layoutKey: ListLayoutKeys.of(
                      SortPreferenceContext.libraryUnread,
                    ),
                  ),
                ),
                if (ref.watch(
                  listAsCoversProvider(
                    ListLayoutKeys.of(SortPreferenceContext.libraryUnread),
                  ),
                )) ...[
                  SliverSeriesGrid(
                    series: filtered,
                    tallyFor: (summary) =>
                        SeriesTally.unread(view.counts[summary.id]!),
                    onTap: (summary) =>
                        () => context.pushRoute(
                          SeriesIssuesRoute(
                            seriesId: summary.id,
                            initialFilter: "unread",
                            seriesName: summary.name,
                          ),
                        ),
                  ),
                ] else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final summary = filtered[index];
                      return SeriesListTile(
                        series: summary,
                        tally: SeriesTally.unread(view.counts[summary.id]!),
                        isFirst: index == 0,
                        isLast: index == filtered.length - 1,
                        onTap: () => context.pushRoute(
                          SeriesIssuesRoute(
                            seriesId: summary.id,
                            initialFilter: "unread",
                            seriesName: summary.name,
                          ),
                        ),
                      );
                    }, childCount: filtered.length),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
