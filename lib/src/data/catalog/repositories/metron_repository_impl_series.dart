part of "metron_repository_impl.dart";

mixin _SeriesRepositoryMixin on _RepositoryState {
  Future<CatalogPage<SeriesList>> getSeriesList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.seriesList,
    key: MetronPageCacheKeys.list("series_list", page, limit),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) =>
        _remote.getSeriesList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onSeriesFetched,
  );

  Future<CatalogPage<SeriesList>> searchSeries(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.seriesSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) =>
        _remote.searchSeries(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onSeriesFetched,
  );

  Future<SeriesDetails> getSeriesDetails(
    int seriesId, {
    bool forceRefresh = false,
  }) => _details(
    name: "series_details",
    id: seriesId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.seriesDetails,
    cache: _local.seriesDetails,
    getRow: _metronEntityDao.getSeries,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: _seriesRowToEntity,
    fetch: _remote.getSeriesDetails,
    parse: SeriesDetailsDto.fromJson,
    store: (dto) async {
      await _upsertSeriesDetails(dto);
      _indexSeriesNames([dto.name]);
    },
    fromDto: (dto) => dto.toEntity(),
  );

  Future<bool> refreshSeriesDetailsOlderThan(
    int seriesId,
    Duration maxAge,
  ) async {
    final cachedAt = await _local.seriesDetails.cachedAt(seriesId);
    if (cachedAt != null && _now().difference(cachedAt) < maxAge) {
      return false;
    }
    await getSeriesDetails(seriesId, forceRefresh: true);
    return true;
  }

  Future<CatalogPage<IssueList>> getSeriesIssueList(
    int seriesId, {
    int page = 1,
    int limit = metronDefaultPageSize,
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    final result = await _page(
      cache: _local.seriesIssueList,
      key: MetronPageCacheKeys.seriesIssueList(
        seriesId,
        page,
        limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      ),
      policy: MetronCachePolicies.seriesIssueList,
      fetch: (cancelToken) => _remote.getSeriesIssueList(
        seriesId,
        page: page,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
        cancelToken: cancelToken,
      ),
      toEntity: (dto) => dto.toEntity(),
      page: page,
      cancelToken: cancelToken,
      forceRefresh: forceRefresh,
      onFetched: _onIssuesFetched,
    );
    if (storeDateGte == null && storeDateLte == null) {
      _rememberIssueCount(seriesId, result.count);
    }
    return result;
  }

  void _rememberIssueCount(int seriesId, int count) {
    if (count <= 0) return;
    unawaited(_metronEntityDao.setIssueCountIfMissing(seriesId, count));
  }

  Future<void> _upsertSeriesDetails(SeriesDetailsDto dto) async {
    final coverUrl = await _metronEntityDao.computeSeriesCoverUrl(dto.id);
    await _metronEntityDao.attachedDatabase.transaction(() async {
      if (dto.publisher != null && dto.publisher!.id > 0) {
        await _metronEntityDao.upsertPublisher(
          MetronPublishersCompanion(
            id: Value(dto.publisher!.id),
            name: Value(dto.publisher!.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      if (dto.imprint != null && dto.imprint!.id > 0) {
        await _metronEntityDao.upsertImprint(
          MetronImprintsCompanion(
            id: Value(dto.imprint!.id),
            name: Value(dto.imprint!.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      await _metronEntityDao.upsertSeries(
        MetronSeriesCompanion(
          id: Value(dto.id),
          name: Value(dto.name),
          sortName: Value(dto.sortName),
          volume: Value(dto.volume),
          seriesTypeId: Value(dto.seriesType?.id),
          seriesTypeName: Value(dto.seriesType?.name),
          status: Value(dto.status),
          publisherId: Value(dto.publisher?.id),
          imprintId: Value(dto.imprint?.id),
          yearBegan: Value(dto.yearBegan),
          yearEnd: Value(dto.yearEnd),
          description: Value(dto.description),
          issueCount: Value(dto.issueCount),
          computedCoverUrl: Value(coverUrl),
          cvId: Value(dto.cvId),
          gcdId: Value(dto.gcdId),
          resourceUrl: Value(dto.resourceUrl),
          modified: Value(dto.modified),
          isFullyHydrated: const Value(true),
        ),
      );

      for (final associated in dto.associated) {
        if (associated.id <= 0) continue;
        final (:name, :year) = splitYear(associated.series);
        await _metronEntityDao.addMissingSeries([
          (id: associated.id, name: name, volume: null, yearBegan: year),
        ]);
        await _junctionDao.insertIgnoreAssociatedSeries(
          AssociatedSeriesCompanion(
            seriesId: Value(dto.id),
            associatedSeriesId: Value(associated.id),
          ),
        );
      }
    });
  }

  Future<SeriesDetails> _seriesRowToEntity(MetronSery row) async {
    SeriesDetailsNamedRef? publisher;
    if (row.publisherId != null) {
      final p = await _metronEntityDao.getPublisher(row.publisherId!);
      if (p != null) {
        publisher = SeriesDetailsNamedRef(id: p.id, name: p.name);
      }
    }

    return SeriesDetails(
      id: row.id,
      name: row.name,
      sortName: row.sortName,
      volume: row.volume,
      seriesType: row.seriesTypeName != null
          ? SeriesDetailsNamedRef(
              id: row.seriesTypeId ?? 0,
              name: row.seriesTypeName!,
            )
          : null,
      status: row.status,
      yearBegan: row.yearBegan,
      yearEnd: row.yearEnd,
      description: row.description,
      issueCount: row.issueCount,
      image: row.computedCoverUrl,
      publisher: publisher,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
