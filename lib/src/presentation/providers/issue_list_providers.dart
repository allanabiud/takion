import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";
import "package:takion/src/presentation/providers/sort_preferences_provider.dart";

/// What Metron can list the issues of.
enum IssueListOwner {
  series(SortPreferenceContext.seriesDetailsIssues),
  character(SortPreferenceContext.characterIssues),
  team(SortPreferenceContext.teamIssues),
  arc(SortPreferenceContext.arcIssues);

  const IssueListOwner(this.sortContext);

  final SortPreferenceContext sortContext;

  Future<CatalogPage<IssueList>> _fetch(
    CatalogRepository metron,
    int id,
    int page, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) {
    final fetch = switch (this) {
      series => metron.getSeriesIssueList,
      character => metron.getCharacterIssueList,
      team => metron.getTeamIssueList,
      arc => metron.getArcIssueList,
    };
    return fetch(
      id,
      page: page,
      cancelToken: cancelToken,
      forceRefresh: forceRefresh,
    );
  }
}

typedef IssueListArgs = ({IssueListOwner owner, int id, int page});

/// A page of issues in the order chosen for that list.
///
/// Metron lists the oldest issues first, so with the newest first the pages
/// are read from the end.
final issueListProvider = AsyncNotifierProvider.autoDispose
    .family<IssueListNotifier, CatalogPage<IssueList>, IssueListArgs>(
      IssueListNotifier.new,
    );

class IssueListNotifier extends AsyncNotifier<CatalogPage<IssueList>> {
  IssueListNotifier(this.args);

  final IssueListArgs args;

  @override
  Future<CatalogPage<IssueList>> build() async {
    ref.keepAliveFor(AppDurations.defaultKeepAlive);
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    return _load(
      ref.watch(sortPreferenceForContextProvider(args.owner.sortContext)),
      cancelToken: cancelToken,
    );
  }

  /// Asks Metron again, also when the page is stored.
  Future<void> refresh() async {
    final page = await _load(
      ref.read(sortPreferenceForContextProvider(args.owner.sortContext)),
      forceRefresh: true,
    );
    if (ref.mounted) state = AsyncData(page);
  }

  Future<CatalogPage<IssueList>> _load(
    ContentSortOption sort, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    final metron = ref.read(catalogRepositoryProvider);
    Future<CatalogPage<IssueList>> fetch(int page) => args.owner._fetch(
      metron,
      args.id,
      page,
      cancelToken: cancelToken,
      forceRefresh: forceRefresh,
    );

    // The first page says how many there are.
    final first = await fetch(1);
    final totalPages = _totalPages(first);
    final wanted = sort == ContentSortOption.dateNewest
        ? (totalPages - args.page + 1).clamp(1, totalPages)
        : args.page;
    final page = wanted == 1 ? first : await fetch(wanted);

    return CatalogPage(
      count: first.count,
      results: sortIssues(page.results, sort),
      currentPage: args.page,
      realPageSize: first.realPageSize,
      next: args.page < totalPages ? "?page=${args.page + 1}" : null,
      previous: args.page > 1 ? "?page=${args.page - 1}" : null,
    );
  }
}

/// The first and the newest issues of a character or team, for its page. An arc
/// is read from the start, so its first issues are enough.
/// [CatalogPage.count] is the number of all issues.
final issuePreviewProvider = FutureProvider.autoDispose
    .family<CatalogPage<IssueList>, ({IssueListOwner owner, int id})>((
      ref,
      args,
    ) async {
      ref.keepAliveFor(AppDurations.defaultKeepAlive);
      final metron = ref.watch(catalogRepositoryProvider);
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      Future<CatalogPage<IssueList>> fetch(int page) =>
          args.owner._fetch(metron, args.id, page, cancelToken: cancelToken);

      final first = await fetch(1);
      final totalPages = _totalPages(first);
      if (totalPages == 1 || args.owner == IssueListOwner.arc) return first;

      final newest = await fetch(totalPages);
      return CatalogPage(
        count: first.count,
        results: [
          ...first.results,
          // The last page can hold only a few.
          if (newest.results.length < _newestWanted && totalPages > 2)
            ...(await fetch(totalPages - 1)).results,
          ...newest.results,
        ],
        realPageSize: first.realPageSize,
      );
    });

const _newestWanted = 10;

int _totalPages(CatalogPage<IssueList> first) {
  final pageSize = first.realPageSize ?? metronDefaultPageSize;
  return pageSize > 0 && first.count > 0 ? (first.count / pageSize).ceil() : 1;
}
