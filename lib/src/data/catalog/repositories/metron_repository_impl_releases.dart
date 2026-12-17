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

  Future<SeriesPublishers> getSeriesPublishers(
    Iterable<int> seriesIds, {
    DateTime? week,
    bool foc = false,
    CancelToken? cancelToken,
  }) async {
    final ids = seriesIds.toSet();
    // A refreshed week can list series that older publisher lists lack.
    final weekListAt = week == null
        ? null
        : await (foc ? _local.focReleases : _local.weeklyReleases).cachedAt(
            MetronPageCacheKeys.week(week),
          );
    final weekKey = week == null
        ? null
        : "${MetronPageCacheKeys.publisherWeek(week, "", foc: foc)}|"
              "${weekListAt?.millisecondsSinceEpoch}";
    final others = _otherPublisherSeries[weekKey] ?? const <int>{};
    final publishers = {for (final id in ids) id: ?_publisherGroups[id]};
    var unknown = ids.difference({...publishers.keys, ...others});
    if (unknown.isNotEmpty) {
      final stored = await _metronEntityDao.getSeriesPublisherNames(unknown);
      for (final MapEntry(:key, :value) in stored.entries) {
        publishers[key] = _publisherGroups[key] = publisherGroupName(value);
      }
      unknown = unknown.difference(stored.keys.toSet());
    }
    if (unknown.isEmpty) return (publishers: publishers, isComplete: true);
    if (week == null) return (publishers: publishers, isComplete: false);

    // One list for each publisher, and only until every series is found.
    for (final publisher in mainPublishers) {
      if (unknown.isEmpty) break;
      final List<IssueList> issues;
      final key = MetronPageCacheKeys.publisherWeek(
        week,
        publisher.query,
        foc: foc,
      );
      final listAt = await _local.publisherReleases.cachedAt(key);
      final isOlderThanWeek =
          listAt != null && weekListAt != null && listAt.isBefore(weekListAt);
      try {
        final page = await _page(
          cache: _local.publisherReleases,
          key: key,
          policy: MetronCachePolicies.weeklyReleasesForDate(week),
          fetch: (cancelToken) => _allPages(
            (page) => _remote.getPublisherReleases(
              week,
              publisherName: publisher.query,
              foc: foc,
              page: page,
              cancelToken: cancelToken,
            ),
            maxPages: metronMaxWeekPages,
          ),
          toEntity: (dto) => dto.toEntity(),
          forceRefresh: isOlderThanWeek,
          cancelToken: cancelToken,
        );
        issues = page.results;
      } catch (error) {
        if (error is DioException && CancelToken.isCancel(error)) rethrow;
        // Without a connection, or while Metron is busy, the rest is not
        // known. They are not put with the other publishers.
        AppLogger.warning(
          "Could not look up the comics of ${publisher.name}",
          error: error,
        );
        return (publishers: publishers, isComplete: false);
      }
      for (final issue in issues) {
        final seriesId = issue.series?.id;
        if (seriesId != null && unknown.remove(seriesId)) {
          publishers[seriesId] = _publisherGroups[seriesId] = publisher.name;
        }
      }
    }
    if (unknown.isNotEmpty) {
      (_otherPublisherSeries[weekKey!] ??= {}).addAll(unknown);
    }
    return (publishers: publishers, isComplete: true);
  }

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
