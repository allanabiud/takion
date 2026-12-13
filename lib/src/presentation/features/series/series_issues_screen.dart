import "package:auto_route/auto_route.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_card.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_details_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_issue_list_provider.dart";
import "package:takion/src/presentation/features/series/series_issue_bulk_actions.dart";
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
      read => isOwned && item.isRead,
      unread => isOwned && !item.isRead,
      wishlist => item.ownershipStatus == LibraryOwnershipStatus.wishlist,
      unrated => (item.rating ?? 0) == 0,
      all || missing => true,
    };
  }
}

/// Whether a series' issues are shown as covers instead of rows.
final _isGridProvider = AsyncNotifierProvider<_IsGridNotifier, bool>(
  _IsGridNotifier.new,
);

class _IsGridNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final settings = ref.watch(driftDatabaseProvider).settingsDao;
    return await settings.getString(SettingsKeys.seriesIssuesAsGrid) == "true";
  }

  Future<void> toggle() async {
    final isGrid = !(state.value ?? false);
    state = AsyncData(isGrid);
    await ref
        .read(driftDatabaseProvider)
        .settingsDao
        .setString(SettingsKeys.seriesIssuesAsGrid, "$isGrid");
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

class _SeriesIssuesScreenState extends ConsumerState<SeriesIssuesScreen> {
  static const _sortContext = SortPreferenceContext.seriesDetailsIssues;

  final _chipKeys = {for (final filter in _Filter.values) filter: GlobalKey()};
  late _Filter _filter = _Filter.parse(widget.initialFilter);
  int _page = 1;

  /// The page shown last, kept in view while the next one loads.
  SeriesIssueListPage? _lastPage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSelectedChip());
  }

  void _setFilter(_Filter filter) {
    if (filter == _filter) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filter = filter;
      _page = 1;
    });
    _showSelectedChip();
  }

  void _showSelectedChip() {
    final chip = _chipKeys[_filter]?.currentContext;
    if (chip == null) return;
    Scrollable.ensureVisible(
      chip,
      alignment: 0.5,
      duration: AppMotion.of(context, AppMotion.standardDuration),
      curve: AppMotion.standard,
    );
  }

  AsyncValue<List<IssueList>> _watchIssues() {
    final id = widget.seriesId;
    switch (_filter) {
      case _Filter.all:
        final page = ref.watch(
          seriesIssueListProvider(
            SeriesIssueListArgs(seriesId: id, page: _page),
          ),
        );
        _lastPage = page.value ?? _lastPage;
        if (page.isLoading && !page.hasValue) {
          if (_lastPage case final last?) return AsyncData(last.results);
        }
        return page.whenData((page) => page.results);
      case _Filter.missing:
        return ref
            .watch(
              seriesMissingIssuesProvider(
                SeriesMissingIssuesArgs(seriesId: id),
              ),
            )
            .whenData(
              (missing) => [
                for (final issue in missing.results)
                  IssueList(
                    id: issue.id,
                    name: "${issue.seriesName} #${issue.issueNumber}",
                    number: issue.issueNumber,
                    image: issue.imageUrl,
                    storeDate: issue.storeDate,
                    coverDate: issue.coverDate,
                    modified: null,
                    series: _seriesRef(issue.seriesId, issue.seriesName),
                  ),
              ],
            );
      default:
        final items = _filter == _Filter.wishlist
            ? ref.watch(wishlistCollectionItemsProvider)
            : ref.watch(seriesCollectionItemsProvider(id));
        return items.whenData(
          (items) => [
            for (final item in items)
              if (item.seriesId == id && _filter.includes(item))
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
              seriesIssueListProvider(
                SeriesIssueListArgs(seriesId: widget.seriesId, page: _page),
              ).notifier,
            )
            .refresh();
      case _Filter.missing:
        ref.invalidate(seriesMissingIssuesProvider);
      default:
        ref.invalidate(seriesCollectionItemsProvider(widget.seriesId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(seriesDetailsProvider(widget.seriesId)).value;
    final name = (widget.seriesName ?? details?.name ?? "Issues").replaceAll(
      RegExp(r"\s*\(\d{4}\)\s*$"),
      "",
    );
    final year = details?.yearBegan;
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(_sortContext),
    );
    final isGrid = ref.watch(_isGridProvider).value ?? false;

    final issuesAsync = _watchIssues();
    final isAll = _filter == _Filter.all;
    final page = isAll ? _lastPage : null;
    final isPageLoading =
        isAll &&
        ref
            .watch(
              seriesIssueListProvider(
                SeriesIssueListArgs(seriesId: widget.seriesId, page: _page),
              ),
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
          if (details?.issueCount case final total? when total > 0)
            _Progress(seriesId: widget.seriesId, total: total),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              spacing: 8,
              children: [
                for (final filter in _Filter.values)
                  ChoiceChip(
                    key: _chipKeys[filter],
                    label: Text(filter.label),
                    selected: filter == _filter,
                    onSelected: (_) => _setFilter(filter),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fadeDuration),
              child: KeyedSubtree(
                key: ValueKey((_filter, isAll ? page?.currentPage : null)),
                child: issuesAsync.when(
                  skipLoadingOnReload: true,
                  loading: () => const RowsSkeleton(),
                  error: (error, _) => AsyncStatePanel.fromFailure(
                    failure: ErrorMapper.fromException(error),
                    onRetry: _refresh,
                  ),
                  data: (issues) => _IssuesView(
                    issues: isAll ? issues : sortIssues(issues, sortOption),
                    count: page?.count ?? issues.length,
                    filter: _filter,
                    sortOption: sortOption,
                    sortContext: _sortContext,
                    isGrid: isGrid,
                    isStale: isPageLoading && page?.currentPage != _page,
                    onRefresh: _refresh,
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

/// How much of the series the user owns and has read.
class _Progress extends ConsumerWidget {
  const _Progress({required this.seriesId, required this.total});

  final int seriesId;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final owned = ref.watch(seriesOwnedCountProvider(seriesId)).value ?? 0;
    final read = ref.watch(seriesReadCountProvider(seriesId)).value ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 12,
            children: [
              Flexible(
                child: Text(
                  "$owned of $total owned",
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                "$read read",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          WavyProgress(value: owned / total, semanticsLabel: "Owned"),
        ],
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
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          PinnedListHeader(
            child: Row(
              children: [
                Expanded(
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
                    padding: const EdgeInsetsDirectional.only(start: 16),
                  ),
                ),
                IconButton(
                  tooltip: isGrid ? "Show as a list" : "Show as covers",
                  color: Theme.of(context).colorScheme.primary,
                  icon: Icon(
                    isGrid
                        ? Icons.view_agenda_outlined
                        : Icons.grid_view_outlined,
                  ),
                  onPressed: ref.read(_isGridProvider.notifier).toggle,
                ),
                const SizedBox(width: 4),
              ],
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
          const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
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

  Widget _buildGrid(BuildContext context) {
    final textHeight = MediaQuery.textScalerOf(context).scale(13) * 1.25;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          const spacing = 12.0;
          final width = constraints.crossAxisExtent;
          final columns = (width / 130).ceil().clamp(2, 8);
          final coverWidth = (width - spacing * (columns - 1)) / columns;
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              mainAxisExtent:
                  coverWidth / (2 / 3) +
                  textHeight +
                  // The gaps and the status row of an IssueCard.
                  AppRadius.inner +
                  30,
            ),
            itemCount: issues.length,
            itemBuilder: (context, index) {
              final issue = issues[index];
              final id = issue.id;
              return IssueCard(
                key: ValueKey(id ?? issue.name),
                width: coverWidth,
                issueId: id,
                imageUrl: issue.image,
                title: "#${issue.number}",
                seriesId: issue.series?.id,
                seriesName: issue.series?.name,
                issueNumber: issue.number,
                releaseDate: issue.storeDate ?? issue.coverDate,
                onTap: id == null
                    ? null
                    : () => context.pushRoute(
                        IssueDetailsRoute(
                          issueId: id,
                          initialImageUrl: issue.image,
                        ),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
