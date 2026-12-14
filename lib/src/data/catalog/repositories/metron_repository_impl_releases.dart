part of "metron_repository_impl.dart";

mixin _ReleasesRepositoryMixin on _RepositoryState {
  Future<List<IssueList>> getWeeklyReleasesForDate(
    DateTime date, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) => _week(
    date,
    cache: _local.weeklyReleases,
    fetch: _remote.getWeeklyReleases,
    forceRefresh: forceRefresh,
    cancelToken: cancelToken,
  );

  Future<List<IssueList>> getFocReleasesForDate(
    DateTime date, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) => _week(
    date,
    cache: _local.focReleases,
    fetch: _remote.getFocReleases,
    forceRefresh: forceRefresh,
    cancelToken: cancelToken,
  );

  /// All issues of a week. A busy week has more than one page.
  Future<List<IssueList>> _week(
    DateTime date, {
    required PagedLocalCache<IssueListDto> cache,
    required Future<PagedResponseDto<IssueListDto>> Function(
      DateTime date, {
      int page,
      CancelToken? cancelToken,
    })
    fetch,
    required bool forceRefresh,
    CancelToken? cancelToken,
  }) async {
    final week = await _page(
      cache: cache,
      key: MetronPageCacheKeys.week(date),
      policy: MetronCachePolicies.weeklyReleasesForDate(date),
      fetch: (cancelToken) => _allPages(
        (page) => fetch(date, page: page, cancelToken: cancelToken),
        maxPages: metronMaxWeekPages,
      ),
      toEntity: (dto) => dto.toEntity(),
      cancelToken: cancelToken,
      forceRefresh: forceRefresh,
      onFetched: _onIssuesFetched,
    );
    return week.results;
  }
}
