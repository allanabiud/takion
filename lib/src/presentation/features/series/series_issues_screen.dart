import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_grid.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_details_provider.dart";
import "package:takion/src/presentation/features/series/series_issue_bulk_actions.dart";
import "package:takion/src/presentation/features/series/widgets/series_shelf.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

enum _Filter {
  all("All"),
  owned("Owned"),
  unread("Unread"),
  read("Read"),
  missing("Missing"),
  wishlist("Wishlist"),
  unrated("Unrated");

  const _Filter(this.label);

  final String label;

  static _Filter parse(String? name) => switch (name) {
    "collected" => owned,
    _ => values.firstWhere((f) => f.name == name, orElse: () => all),
  };

  bool includes(CollectionItem item) {
    final isOwned = item.ownershipStatus == LibraryOwnershipStatus.owned;
    return switch (this) {
      owned => isOwned,
      read => item.isRead,
      unread => isOwned && !item.isRead,
      wishlist => item.ownershipStatus == LibraryOwnershipStatus.wishlist,
      unrated => item.isRead && (item.rating ?? 0) <= 0,
      all || missing => true,
    };
  }
}

@RoutePage()
class SeriesIssuesScreen extends ConsumerStatefulWidget {
  const SeriesIssuesScreen({
    super.key,
    @pathParam required this.seriesId,
    this.initialFilter,
    this.seriesName,
  });

  final int seriesId;
  final String? initialFilter;
  final String? seriesName;

  @override
  ConsumerState<SeriesIssuesScreen> createState() => _SeriesIssuesScreenState();
}

class _SeriesIssuesScreenState extends ConsumerState<SeriesIssuesScreen>
    with SingleTickerProviderStateMixin {
  static const _sortContext = SortPreferenceContext.seriesDetailsIssues;

  late _Filter _filter = _Filter.parse(widget.initialFilter);
  late final _tabs = TabController(
    length: _Filter.values.length,
    initialIndex: _filter.index,
    vsync: this,
  )..addListener(_onTab);
  int _page = 1;

  /// The page shown last, kept in view while the next one loads.
  CatalogPage<IssueList>? _lastPage;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _onTab() {
    final filter = _Filter.values[_tabs.index];
    if (filter == _filter) return;
    setState(() {
      _filter = filter;
      _page = 1;
    });
  }

  AsyncValue<List<IssueList>> _watchIssues(_Filter filter) {
    final id = widget.seriesId;
    switch (filter) {
      case _Filter.all:
        final page = ref.watch(
          issueListProvider((
            owner: IssueListOwner.series,
            id: id,
            page: _page,
          )),
        );
        _lastPage = page.value ?? _lastPage;
        if (page.isLoading && !page.hasValue) {
          if (_lastPage case final last?) return AsyncData(last.results);
        }
        return page.whenData((page) => page.results);
      case _Filter.missing:
        return ref.watch(seriesMissingIssuesProvider(id));
      default:
        final items = filter == _Filter.wishlist
            ? ref.watch(wishlistCollectionItemsProvider)
            : ref.watch(seriesCollectionItemsProvider(id));
        return items.whenData(
          (items) => [
            for (final item in items)
              if (item.seriesId == id && filter.includes(item))
                IssueList(
                  id: item.issueId > 0 ? item.issueId : item.id,
                  name: "${item.seriesName} #${item.issueNumber}",
                  number: item.issueNumber,
                  storeDate: item.issue?.storeDate,
                  coverDate: item.issue?.coverDate,
                  image: item.imageUrl,
                  modified: item.modified,
                  series: _seriesRef(item.seriesId, item.seriesName),
                ),
          ],
        );
    }
  }

  Series _seriesRef(int id, String name) =>
      Series(id: id, name: name, volume: null, yearBegan: null);

  Future<void> _refresh() async {
    switch (_filter) {
      case _Filter.all:
        await ref
            .read(
              issueListProvider((
                owner: IssueListOwner.series,
                id: widget.seriesId,
                page: _page,
              )).notifier,
            )
            .refresh();
      case _Filter.missing:
        await refreshAllSeriesIssues(ref, widget.seriesId);
      default:
        ref.invalidate(seriesCollectionItemsProvider(widget.seriesId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(seriesDetailsProvider(widget.seriesId));
    final details = detailsAsync.value;
    // In its loading form until the details say whether the series has any
    // issues, so the list below does not move when they arrive.
    final hasShelf = details == null
        ? !detailsAsync.hasError
        : (details.issueCount ?? 0) > 0;
    final name = (widget.seriesName ?? details?.name ?? "Issues").replaceAll(
      RegExp(r"\s*\(\d{4}\)\s*$"),
      "",
    );
    final year = details?.yearBegan;
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(_sortContext),
    );
    final isGrid = ref.watch(
      listAsCoversProvider(ListLayoutKeys.of(_sortContext)),
    );

    final current = _watchIssues(_filter);
    final isAll = _filter == _Filter.all;
    final page = isAll ? _lastPage : null;
    final isPageLoading =
        isAll &&
        ref
            .watch(
              issueListProvider((
                owner: IssueListOwner.series,
                id: widget.seriesId,
                page: _page,
              )),
            )
            .isLoading;
    final pageSize = page?.realPageSize ?? metronDefaultPageSize;
    final totalPages = page != null && pageSize > 0
        ? (page.count / pageSize).ceil()
        : 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          year == null ? name : "$name ($year)",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.checklist),
            tooltip: "Change several issues",
            onPressed: () => showSeriesIssueBulkActionsSheet(
              context: context,
              ref: ref,
              seriesId: widget.seriesId,
              seriesName: name,
              seriesYear: year,
            ),
          ),
          const SizedBox(width: 4),
        ],
        bottom: AppBarLoadingLine(isLoading: isPageLoading && page != null),
      ),
      extendBody: true,
      bottomNavigationBar: totalPages > 1
          ? PageBar(
              currentPage: _page,
              totalPages: totalPages,
              isLoading: isPageLoading,
              onPrevious: _page > 1 ? () => setState(() => _page--) : null,
              onNext: _page < totalPages ? () => setState(() => _page++) : null,
            )
          : null,
      body: Column(
        children: [
          if (hasShelf)
            SpacedPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SeriesShelf(
                seriesId: widget.seriesId,
                total: details?.issueCount,
              ),
            ),
          Padding(
            padding: EdgeInsets.only(top: hasShelf ? 0 : 4),
            child: ConnectedTabBar(
              controller: _tabs,
              isScrollable: true,
              labels: [for (final filter in _Filter.values) filter.label],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                for (final filter in _Filter.values)
                  _buildTab(
                    filter,
                    issuesAsync: filter == _filter ? current : null,
                    sortOption: sortOption,
                    isGrid: isGrid,
                    page: page,
                    isPageLoading: isPageLoading,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(
    _Filter filter, {
    required AsyncValue<List<IssueList>>? issuesAsync,
    required ContentSortOption sortOption,
    required bool isGrid,
    required CatalogPage<IssueList>? page,
    required bool isPageLoading,
  }) {
    // All and Missing ask Metron, so they wait until the user settles on
    // them. The rest are on the device and show while swiping past.
    if (issuesAsync == null &&
        (filter == _Filter.all || filter == _Filter.missing)) {
      return const RowsSkeleton();
    }
    final isAll = filter == _Filter.all;
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fadeDuration),
      child: KeyedSubtree(
        key: ValueKey(isAll ? page?.currentPage : null),
        child: (issuesAsync ?? _watchIssues(filter)).when(
          skipLoadingOnReload: true,
          loading: () => const RowsSkeleton(),
          error: (error, _) => AsyncStatePanel.fromFailure(
            failure: ErrorMapper.fromException(error),
            onRetry: _refresh,
          ),
          data: (issues) => _IssuesView(
            issues: isAll ? issues : sortIssues(issues, sortOption),
            count: isAll ? page?.count ?? issues.length : issues.length,
            filter: filter,
            sortOption: sortOption,
            sortContext: _sortContext,
            isGrid: isGrid,
            isStale: isAll && isPageLoading && page?.currentPage != _page,
            onRefresh: _refresh,
          ),
        ),
      ),
    );
  }
}

class _IssuesView extends ConsumerWidget {
  const _IssuesView({
    required this.issues,
    required this.count,
    required this.filter,
    required this.sortOption,
    required this.sortContext,
    required this.isGrid,
    required this.isStale,
    required this.onRefresh,
  });

  final List<IssueList> issues;
  final int count;
  final _Filter filter;
  final ContentSortOption sortOption;
  final SortPreferenceContext sortContext;
  final bool isGrid;
  final bool isStale;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ExpressiveRefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          PinnedListHeader(
            child: ListHeader(
              count: count,
              unit: "issue",
              sortLabel: contentSortLabel(sortOption),
              onSortTap: () => showSortBottomSheet(
                context,
                ref,
                sortContext,
                contentSortLabel,
              ),
              layoutKey: ListLayoutKeys.of(sortContext),
            ),
          ),
          if (issues.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyContentState(
                icon: Icons.menu_book_outlined,
                message: switch (filter) {
                  _Filter.all => "Metron has no issues for this series yet.",
                  _Filter.owned => "You own none of these yet.",
                  _Filter.unread => "Nothing left to read here.",
                  _Filter.read => "You have not read any of these yet.",
                  _Filter.missing => "You are not missing any issues.",
                  _Filter.wishlist => "None of these are on your wishlist.",
                  _Filter.unrated => "Nothing left to rate here.",
                },
              ),
            )
          else
            SliverStale(
              isStale: isStale,
              sliver: isGrid ? _buildGrid(context) : _buildRows(),
            ),
          SliverPadding(
            padding: EdgeInsets.only(bottom: FloatingDock.bottomSpace(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildRows() => SliverList.builder(
    itemCount: issues.length,
    itemBuilder: (context, index) => IssueListTile(
      issue: issues[index],
      isFirst: index == 0,
      isLast: index == issues.length - 1,
    ),
  );

  Widget _buildGrid(BuildContext context) =>
      SliverIssueGrid(issues: issues, showSeries: false);
}
