import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/common/search_utils.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/arcs/providers/arc_search_provider.dart";
import "package:takion/src/presentation/features/characters/providers/character_search_provider.dart";
import "package:takion/src/presentation/features/creators/providers/creator_search_provider.dart";
import "package:takion/src/presentation/features/imprints/providers/imprint_search_provider.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/issues/providers/issue_search_provider.dart";
import "package:takion/src/presentation/features/publishers/providers/publisher_search_provider.dart";
import "package:takion/src/presentation/features/search/providers/library_search_provider.dart";
import "package:takion/src/presentation/features/search/providers/search_state_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_search_provider.dart";
import "package:takion/src/presentation/features/series/series_list_tile.dart";
import "package:takion/src/presentation/features/teams/providers/team_search_provider.dart";
import "package:takion/src/presentation/features/universes/providers/universe_search_provider.dart";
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

/// One page of results of any type.
typedef _ResultsPage<T> = (
  AsyncValue<Object> state,
  List<T>? results,
  int? count,
  SearchPageMixin? links,
);

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  late final _controller = TextEditingController(text: widget.query);
  final _chipKeys = {
    for (final target in SearchTarget.values) target: GlobalKey(),
  };
  late String _query = widget.query.trim();
  late SearchTarget _target = SearchTarget.values.firstWhere(
    (target) => target.label.toLowerCase() == widget.searchChoice.toLowerCase(),
    orElse: () => SearchTarget.issues,
  );
  int _page = 1;

  /// The results shown last, kept in view while the next page loads.
  (SearchTarget, String, Object)? _lastPage;

  @override
  void initState() {
    super.initState();
    Future.microtask(_remember);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSelectedChip());
  }

  @override
  void dispose() {
    _controller.dispose();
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
    _showSelectedChip();
  }

  void _showSelectedChip() {
    final chip = _chipKeys[_target]?.currentContext;
    if (chip == null) return;
    Scrollable.ensureVisible(
      chip,
      alignment: 0.5,
      duration: AppMotion.of(context, AppMotion.standardDuration),
      curve: AppMotion.standard,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _SearchField(
                controller: _controller,
                hint: _target.hint,
                onSubmitted: _search,
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  for (final target in SearchTarget.values)
                    ChoiceChip(
                      key: _chipKeys[target],
                      label: Text(target.label),
                      selected: target == _target,
                      onSelected: (_) => _setTarget(target),
                    ),
                ],
              ),
            ),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final args = SearchArgs(query: _query, page: _page);
    return switch (_target) {
      SearchTarget.series => _section<SeriesList>(
        page: switch (ref.watch(seriesSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
        refresh: () => ref.read(seriesSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchSeries,
        sort: sortSeries,
        tile: (item, isFirst, isLast) =>
            SeriesListTile(series: item, isFirst: isFirst, isLast: isLast),
        emptyIcon: Icons.collections_bookmark_outlined,
        fromLibrary: [
          if (ref.watch(librarySeriesSearchProvider(_query)).value
              case final matches?)
            for (final (i, match) in matches.indexed)
              SeriesListTile(
                series: match.series,
                ownedCount: match.ownedCount,
                showProgressBar: (match.series.issueCount ?? 0) > 0,
                isFirst: i == 0,
                isLast: i == matches.length - 1,
              ),
        ],
      ),
      SearchTarget.issues => _section<IssueList>(
        page: switch (ref.watch(issueSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
        refresh: () => ref.read(issueSearchProvider(args).notifier).refresh(),
        sortContext: SortPreferenceContext.searchIssues,
        sort: sortIssues,
        tile: (item, isFirst, isLast) =>
            IssueListTile(issue: item, isFirst: isFirst, isLast: isLast),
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
        page: switch (ref.watch(characterSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(creatorSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(universeSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(imprintSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(teamSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(publisherSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
        page: switch (ref.watch(arcSearchProvider(args))) {
          final page => (
            page,
            page.value?.results,
            page.value?.count,
            page.value,
          ),
        },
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
    required _ResultsPage<T> page,
    required Future<void> Function() refresh,
    required SortPreferenceContext sortContext,
    required List<T> Function(List<T> items, ContentSortOption option) sort,
    required Widget Function(T item, bool isFirst, bool isLast) tile,
    required IconData emptyIcon,
    List<Widget> fromLibrary = const [],
  }) {
    final (state, results, _, _) = page;
    var shown = page;
    if (results != null) {
      _lastPage = (_target, _query, page);
    } else if (_lastPage case (
      final target,
      final query,
      final Object last,
    ) when target == _target && query == _query) {
      shown = last as _ResultsPage<T>;
    }
    final (_, items, count, links) = shown;
    final noun = _target.label.toLowerCase();

    final library = <Widget>[
      if (fromLibrary.isNotEmpty && _page == 1) ...[
        const _SectionTitle("In your library"),
        SliverList.list(children: fromLibrary),
        _SectionTitle("${_target.label} on Metron"),
      ],
    ];

    if (items == null) {
      final body = state.hasError
          ? AsyncStatePanel.fromFailure(
              failure: ErrorMapper.fromException(state.error!),
              onRetry: () => unawaited(_refresh(refresh)),
            )
          : const RowsSkeleton();
      return CustomScrollView(
        slivers: [
          ...library,
          SliverFillRemaining(hasScrollBody: !state.hasError, child: body),
        ],
      );
    }

    final sortOption = ref.watch(sortPreferenceForContextProvider(sortContext));
    final previous = links?.previousPage;
    final next = links?.nextPage;
    return PagedSearchSection<T>(
      items: sort(items, sortOption),
      totalCount: count ?? items.length,
      currentPage: _page,
      totalPages: ((count ?? 0) / metronDefaultPageSize).ceil().clamp(1, 99999),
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
      isLoading: state.isLoading,
      leading: library,
      emptyIcon: emptyIcon,
      emptyMessage: 'No $noun found for "$_query".',
      itemBuilder: (context, index, item, isFirst, isLast) =>
          tile(item, isFirst, isLast),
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
  Widget build(BuildContext context) => SliverPadding(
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
