import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/widgets/activity_log_view.dart";
import "package:takion/src/presentation/features/library/providers/shelf_series_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_grid.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class ReadScreen extends ConsumerStatefulWidget {
  const ReadScreen({super.key});

  @override
  ConsumerState<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends ConsumerState<ReadScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;
  String _debouncedSearchQuery = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      _searchDebounceTimer?.cancel();
      setState(() {
        _isSearching = false;
        _debouncedSearchQuery = "";
        _searchController.clear();
      });
    }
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
            : const Text("Read comics"),
        bottom: ConnectedTabBar(
          controller: _tabController,
          labels: const ["Browse", "Activity"],
        ),
        actions: [
          AnimatedBuilder(
            animation: _tabController,
            builder: (context, _) {
              if (_tabController.index != 0 || _isSearching) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: "Search",
                onPressed: () => setState(() => _isSearching = true),
                icon: const Icon(Icons.search),
              );
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ReadBrowseTab(
            isSearching: _isSearching,
            searchQuery: _debouncedSearchQuery,
          ),
          const ActivityLogView(typeFilter: ActivityEventType.read),
        ],
      ),
    );
  }
}

class _ReadBrowseTab extends ConsumerStatefulWidget {
  final bool isSearching;
  final String searchQuery;

  const _ReadBrowseTab({required this.isSearching, required this.searchQuery});

  @override
  ConsumerState<_ReadBrowseTab> createState() => _ReadBrowseTabState();
}

class _ReadBrowseTabState extends ConsumerState<_ReadBrowseTab>
    with AutomaticKeepAliveClientMixin {
  static const _initialVisibleCount = 200;
  static const _appendCount = 200;
  static const _nearEndExtent = 800;

  final ScrollController _scrollController = ScrollController();
  late int _visibleCount = _initialVisibleCount;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _nearEndExtent) {
      setState(() => _visibleCount += _appendCount);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final viewAsync = ref.watch(
      shelfSeriesViewProvider((
        shelf: Shelf.read,
        query: widget.isSearching ? widget.searchQuery : "",
      )),
    );
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(SortPreferenceContext.libraryRead),
    );

    ref.listen(
      shelfSeriesViewProvider((
        shelf: Shelf.read,
        query: widget.isSearching ? widget.searchQuery : "",
      )),
      (previous, next) {
        if (previous?.value?.series.length != next.value?.series.length &&
            _visibleCount != _initialVisibleCount) {
          _visibleCount = _initialVisibleCount;
        }
      },
    );

    return viewAsync.when(
      skipLoadingOnReload: true,
      loading: () => const RowsSkeleton(),
      error: (error, _) => const AsyncStatePanel.error(
        errorMessage: "Failed to load read series",
      ),
      data: (view) {
        final filtered = view.series;
        if (filtered.isEmpty) {
          return ExpressiveRefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(shelfSeriesProvider(Shelf.read)),
            child: const CustomScrollView(
              physics: AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyContentState(
                    icon: Icons.check_circle,
                    message: "No read comics in your collection.",
                  ),
                ),
              ],
            ),
          );
        }

        final visibleCount = filtered.length < _visibleCount
            ? filtered.length
            : _visibleCount;
        final visible = filtered.sublist(0, visibleCount);
        final hasMore = visibleCount < filtered.length;

        return ExpressiveRefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(shelfSeriesProvider(Shelf.read)),
          child: Stack(
            children: [
              CustomScrollView(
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
                        SortPreferenceContext.libraryRead,
                        contentSortLabel,
                      ),
                      layoutKey: ListLayoutKeys.of(
                        SortPreferenceContext.libraryRead,
                      ),
                    ),
                  ),
                  if (ref.watch(
                    listAsCoversProvider(
                      ListLayoutKeys.of(SortPreferenceContext.libraryRead),
                    ),
                  )) ...[
                    SliverSeriesGrid(
                      series: visible,
                      tallyFor: (summary) =>
                          SeriesTally.read(view.counts[summary.id]!),
                      onTap: (summary) =>
                          () => context.pushRoute(
                            SeriesIssuesRoute(
                              seriesId: summary.id,
                              initialFilter: "read",
                              seriesName: summary.name,
                            ),
                          ),
                    ),
                    if (hasMore)
                      const SliverToBoxAdapter(
                        child: SpacedPadding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: StarLoader(),
                            ),
                          ),
                        ),
                      ),
                  ] else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (index >= visible.length) {
                            return const SpacedPadding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: StarLoader(),
                                ),
                              ),
                            );
                          }
                          final summary = visible[index];
                          return RepaintBoundary(
                            child: SeriesListTile(
                              series: summary,
                              tally: SeriesTally.read(view.counts[summary.id]!),
                              isFirst: index == 0,
                              isLast: !hasMore && index == visible.length - 1,
                              onTap: () => context.pushRoute(
                                SeriesIssuesRoute(
                                  seriesId: summary.id,
                                  initialFilter: "read",
                                  seriesName: summary.name,
                                ),
                              ),
                            ),
                          );
                        },
                        childCount: hasMore
                            ? visible.length + 1
                            : visible.length,
                      ),
                    ),
                ],
              ),
              Positioned(
                right: 16,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
                child: ScrollToTopFab(controller: _scrollController),
              ),
            ],
          ),
        );
      },
    );
  }
}
