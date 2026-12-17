import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_grid.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/search/providers/catalog_search_providers.dart";
import "package:takion/src/presentation/features/search/providers/library_search_provider.dart";
import "package:takion/src/presentation/features/search/providers/search_state_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_grid.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

@RoutePage()
class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({
    super.key,
    required this.query,
    this.searchChoice = "Issues",
  });

  final String query;

  /// The label of a [SearchTarget].
  final String searchChoice;

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen>
    with SingleTickerProviderStateMixin {
  late final _controller = TextEditingController(text: widget.query);
  late String _query = widget.query.trim();
  late SearchTarget _target = SearchTarget.values.firstWhere(
    (target) => target.label.toLowerCase() == widget.searchChoice.toLowerCase(),
    orElse: () => SearchTarget.issues,
  );
  late final TabController _tabs = TabController(
    length: SearchTarget.values.length,
    initialIndex: _target.index,
    vsync: this,
  )..addListener(() => _setTarget(SearchTarget.values[_tabs.index]));
  int _page = 1;

  /// The results shown last, kept in view while the next page loads.
  (SearchTarget, String, Object)? _lastPage;

  @override
  void initState() {
    super.initState();
    Future.microtask(_remember);
  }

  @override
  void dispose() {
    _controller.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _remember() {
    if (mounted && _query.isNotEmpty) {
      ref.read(searchStateProvider.notifier).addHistory(_query);
    }
  }

  void _search(String text) {
    final query = text.trim();
    if (query.isEmpty || query == _query) return;
    setState(() {
      _query = query;
      _page = 1;
    });
    _remember();
  }

  void _setTarget(SearchTarget target) {
    if (target == _target) return;
    HapticFeedback.selectionClick();
    setState(() {
      _target = target;
      _page = 1;
    });
    ref.read(searchStateProvider.notifier).setTarget(target);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SpacedPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _SearchField(
                controller: _controller,
                hint: _target.hint,
                onSubmitted: _search,
              ),
            ),
            ConnectedTabBar(
              controller: _tabs,
              isScrollable: true,
              labels: [for (final target in SearchTarget.values) target.label],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  // Each search asks Metron, so a tab only searches once the
                  // user settles on it, not while swiping past.
                  for (final target in SearchTarget.values)
                    target == _target ? _buildResults() : const RowsSkeleton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final args = (query: _query, page: _page);
    return switch (_target) {
      SearchTarget.series => _section<SeriesList>(
        page: ref.watch(seriesSearchProvider(args)),
        refresh: () => ref.read(seriesSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchSeries,
        sort: sortSeries,
        tile: (item, isFirst, isLast) =>
            SeriesListTile(series: item, isFirst: isFirst, isLast: isLast),
        grid: (items) => SliverSeriesGrid(series: items),
        emptyIcon: Icons.collections_bookmark_outlined,
        fromLibrary: [
          if (ref.watch(librarySeriesSearchProvider(_query)).value
              case final matches?)
            for (final (i, match) in matches.indexed)
              SeriesListTile(
                series: match.series,
                isFirst: i == 0,
                isLast: i == matches.length - 1,
              ),
        ],
      ),
      SearchTarget.issues => _section<IssueList>(
        page: ref.watch(issueSearchProvider(args)),
        refresh: () => ref.read(issueSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchIssues,
        sort: sortIssues,
        tile: (item, isFirst, isLast) =>
            IssueListTile(issue: item, isFirst: isFirst, isLast: isLast),
        grid: (items) => SliverIssueGrid(issues: items),
        emptyIcon: Icons.menu_book_outlined,
        fromLibrary: [
          if (ref.watch(libraryIssueSearchProvider(_query)).value
              case final matches?)
            for (final (i, issue) in matches.indexed)
              IssueListTile(
                issue: issue,
                allowRemoteHydration: false,
                isFirst: i == 0,
                isLast: i == matches.length - 1,
              ),
        ],
      ),
      SearchTarget.characters => _section<CharacterList>(
        page: ref.watch(characterSearchProvider(args)),
        refresh: () =>
            ref.read(characterSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchCharacters,
        sort: sortCharacters,
        tile: (item, isFirst, isLast) => PersonListTile(
          characterId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
        ),
        emptyIcon: Icons.people_outline,
      ),
      SearchTarget.creators => _section<CreatorList>(
        page: ref.watch(creatorSearchProvider(args)),
        refresh: () => ref.read(creatorSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchCreators,
        sort: sortCreators,
        tile: (item, isFirst, isLast) => PersonListTile(
          creatorId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
        ),
        emptyIcon: Icons.brush_outlined,
      ),
      SearchTarget.universes => _section<UniverseList>(
        page: ref.watch(universeSearchProvider(args)),
        refresh: () =>
            ref.read(universeSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchUniverses,
        sort: sortUniverses,
        tile: (item, isFirst, isLast) => EntityListTile(
          entityType: "universe",
          entityId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () =>
              context.pushRoute(UniverseDetailsRoute(universeId: item.id)),
        ),
        emptyIcon: Icons.language_outlined,
      ),
      SearchTarget.imprints => _section<ImprintList>(
        page: ref.watch(imprintSearchProvider(args)),
        refresh: () => ref.read(imprintSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchImprints,
        sort: sortImprints,
        tile: (item, isFirst, isLast) => EntityListTile(
          entityType: "imprint",
          entityId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () =>
              context.pushRoute(ImprintDetailsRoute(imprintId: item.id)),
        ),
        emptyIcon: Icons.local_offer_outlined,
      ),
      SearchTarget.teams => _section<TeamList>(
        page: ref.watch(teamSearchProvider(args)),
        refresh: () => ref.read(teamSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchTeams,
        sort: sortTeams,
        tile: (item, isFirst, isLast) => EntityListTile(
          entityType: "team",
          entityId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () => context.pushRoute(TeamDetailsRoute(teamId: item.id)),
        ),
        emptyIcon: Icons.groups_outlined,
      ),
      SearchTarget.publishers => _section<PublisherList>(
        page: ref.watch(publisherSearchProvider(args)),
        refresh: () =>
            ref.read(publisherSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchPublishers,
        sort: sortPublishers,
        tile: (item, isFirst, isLast) => EntityListTile(
          entityType: "publisher",
          entityId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () =>
              context.pushRoute(PublisherDetailsRoute(publisherId: item.id)),
        ),
        emptyIcon: Icons.business_outlined,
      ),
      SearchTarget.arcs => _section<ArcList>(
        page: ref.watch(arcSearchProvider(args)),
        refresh: () => ref.read(arcSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchArcs,
        sort: sortArcs,
        tile: (item, isFirst, isLast) => EntityListTile(
          entityType: "arc",
          entityId: item.id,
          name: item.name,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () => context.pushRoute(ArcDetailsRoute(arcId: item.id)),
        ),
        emptyIcon: Icons.auto_stories_outlined,
      ),
    };
  }

  Widget _section<T>({
    required AsyncValue<CatalogPage<T>> page,
    required Future<void> Function() refresh,
    required SortPreferenceContext sortContext,
    required List<T> Function(List<T> items, ContentSortOption option) sort,
    required Widget Function(T item, bool isFirst, bool isLast) tile,
    required IconData emptyIcon,
    List<Widget> fromLibrary = const [],
    Widget Function(List<T> items)? grid,
  }) {
    var shown = page.value;
    if (shown != null) {
      _lastPage = (_target, _query, shown);
    } else if (_lastPage case (
      final target,
      final query,
      final CatalogPage<T> last,
    ) when target == _target && query == _query) {
      shown = last;
    }
    final noun = _target.label.toLowerCase();

    final library = <Widget>[
      if (fromLibrary.isNotEmpty && _page == 1) ...[
        const _SectionTitle("In your library"),
        SliverList.list(children: fromLibrary),
        _SectionTitle("${_target.label} on Metron"),
      ],
    ];

    if (shown == null) {
      final body = page.hasError
          ? AsyncStatePanel.fromFailure(
              failure: ErrorMapper.fromException(page.error!),
              onRetry: () => unawaited(_refresh(refresh)),
            )
          : const RowsSkeleton();
      return CustomScrollView(
        slivers: [
          ...library,
          SliverFillRemaining(hasScrollBody: !page.hasError, child: body),
        ],
      );
    }

    final sortOption = ref.watch(sortPreferenceForContextProvider(sortContext));
    final previous = shown.previousPage;
    final next = shown.nextPage;
    final pageSize = next == null || shown.results.isEmpty
        ? metronDefaultPageSize
        : shown.realPageSize ?? shown.results.length;
    return PagedSearchSection<T>(
      items: sort(shown.results, sortOption),
      totalCount: shown.count,
      currentPage: _page,
      totalPages: next == null ? _page : (shown.count / pageSize).ceil(),
      hasPrevious: previous != null,
      hasNext: next != null,
      onPreviousPage: previous == null
          ? null
          : () => setState(() => _page = previous),
      onNextPage: next == null ? null : () => setState(() => _page = next),
      sortOption: sortOption,
      sortContext: sortContext,
      sortLabelFn: contentSortLabel,
      onRefresh: () => _refresh(refresh),
      isLoading: page.isLoading,
      leading: library,
      emptyIcon: emptyIcon,
      emptyMessage: 'No $noun found for "$_query".',
      itemBuilder: (context, index, item, isFirst, isLast) =>
          tile(item, isFirst, isLast),
      gridBuilder: grid,
    );
  }

  Future<void> _refresh(Future<void> Function() refresh) async {
    try {
      await refresh();
    } catch (error) {
      if (!mounted) return;
      TakionAlerts.safeError(context, error, userMessage: "Refresh failed");
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => SliverSpacedPadding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    sliver: SliverToBoxAdapter(child: SectionHeader(title: title)),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            const SizedBox(width: 4),
            BackButton(color: colors.onSurfaceVariant),
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmitted,
                decoration: InputDecoration(
                  hintText: hint,
                  border: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: "Clear",
                      icon: const Icon(Icons.close),
                      color: colors.onSurfaceVariant,
                      onPressed: controller.clear,
                    ),
            ),
            IconButton(
              tooltip: "Scan barcode",
              icon: const Icon(LucideIcons.scanBarcode),
              color: colors.primary,
              onPressed: () => context.pushRoute(const BarcodeScannerRoute()),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
