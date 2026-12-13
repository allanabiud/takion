part of "metron_repository_impl.dart";

mixin _SeriesRepositoryMixin on _RepositoryState {
  Future<SeriesSearchPage> searchSeries(
    String query, {
    String? nextUrl,
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    final cachedDtos = await _localDataSource.getSeriesSearchResults(
      query,
      page: page,
      limit: limit,
    );
    final cachedAt = await _localDataSource.getSeriesSearchResultsCachedAt(
      query,
      page: page,
      limit: limit,
    );
    final cachedMeta = await _localDataSource.getSeriesSearchResultsMeta(
      query,
      page: page,
      limit: limit,
    );

    if (!forceRefresh && cachedDtos != null && cachedDtos.isNotEmpty) {
      final isFresh =
          cachedAt != null &&
          MetronCachePolicies.searchResults.isFresh(cachedAt, _now());
      if (!isFresh) {
        _refreshInBackground(
          task: () async {
            final remotePage = nextUrl != null
                ? await _remoteDataSource.searchSeries(
                    query,
                    nextUrl: Uri.parse(nextUrl),
                    cancelToken: cancelToken,
                  )
                : await _remoteDataSource.searchSeries(
                    query,
                    page: page,
                    cancelToken: cancelToken,
                  );
            await _localDataSource.cacheSeriesSearchResults(
              query,
              remotePage.results,
              page: page,
              limit: limit,
              count: remotePage.count,
              next: remotePage.next,
              previous: remotePage.previous,
            );
            _upsertSeriesListStubs(remotePage.results);
            for (final dto in remotePage.results) {
              if (dto.series.trim().isNotEmpty) _indexSeriesName(dto.series);
            }
          },
          cacheKey: 'search:series:$query:${nextUrl ?? "$page"}',
          cooldown: MetronCachePolicies.searchResults.refreshCooldown,
        );
      }
      if (cachedMeta != null) {
        return SeriesSearchPage(
          count: cachedMeta.count,
          next: cachedMeta.next,
          previous: cachedMeta.previous,
          results: cachedDtos.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }
    }

    try {
      final key = nextUrl ?? "$query|$page|$limit|$forceRefresh";
      return _coalesce(_seriesSearchInFlight, key, () async {
        final remotePage = nextUrl != null
            ? await _remoteDataSource.searchSeries(
                query,
                nextUrl: Uri.parse(nextUrl),
                cancelToken: cancelToken,
              )
            : await _remoteDataSource.searchSeries(
                query,
                page: page,
                cancelToken: cancelToken,
              );
        await _localDataSource.cacheSeriesSearchResults(
          query,
          remotePage.results,
          page: page,
          limit: limit,
          count: remotePage.count,
          next: remotePage.next,
          previous: remotePage.previous,
        );
        _upsertSeriesListStubs(remotePage.results);
        for (final dto in remotePage.results) {
          if (dto.series.trim().isNotEmpty) _indexSeriesName(dto.series);
        }
        return SeriesSearchPage(
          count: remotePage.count,
          next: remotePage.next,
          previous: remotePage.previous,
          results: remotePage.results.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }, timeout: const Duration(seconds: 30));
    } catch (error) {
      if (_isCancelled(error)) rethrow;
      if (cachedDtos != null && cachedDtos.isNotEmpty && cachedMeta != null) {
        return SeriesSearchPage(
          count: cachedMeta.count,
          next: cachedMeta.next,
          previous: cachedMeta.previous,
          results: cachedDtos.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }
      rethrow;
    }
  }

  Future<SeriesListPage> getSeriesList({
    String? nextUrl,
    int page = 1,
    bool forceRefresh = false,
    int limit = metronDefaultPageSize,
    DateTime? modifiedGt,
    CancelToken? cancelToken,
  }) async {
    final cachedDtos = await _localDataSource.getSeriesListResults(
      page: page,
      limit: limit,
      modifiedGt: modifiedGt,
    );
    final cachedAt = await _localDataSource.getSeriesListResultsCachedAt(
      page: page,
      limit: limit,
      modifiedGt: modifiedGt,
    );
    final cachedMeta = await _localDataSource.getSeriesListResultsMeta(
      page: page,
      limit: limit,
      modifiedGt: modifiedGt,
    );

    if (!forceRefresh && cachedDtos != null && cachedDtos.isNotEmpty) {
      final isFresh =
          cachedAt != null &&
          MetronCachePolicies.searchResults.isFresh(cachedAt, _now());
      if (!isFresh) {
        _refreshInBackground(
          task: () async {
            final remotePage = nextUrl != null
                ? await _remoteDataSource.getSeriesList(
                    nextUrl: Uri.parse(nextUrl),
                    modifiedGt: modifiedGt,
                    cancelToken: cancelToken,
                  )
                : await _remoteDataSource.getSeriesList(
                    page: page,
                    modifiedGt: modifiedGt,
                    cancelToken: cancelToken,
                  );
            await _localDataSource.cacheSeriesListResults(
              remotePage.results,
              page: page,
              limit: limit,
              modifiedGt: modifiedGt,
              count: remotePage.count,
              next: remotePage.next,
              previous: remotePage.previous,
            );
            _upsertSeriesListStubs(remotePage.results);
          },
          cacheKey: 'series_list:${nextUrl ?? "$page"}|$modifiedGt',
          cooldown: MetronCachePolicies.searchResults.refreshCooldown,
        );
      }
      if (cachedMeta != null) {
        AppPerformanceMetrics.instance.recordCacheHit("series_list");
        return SeriesListPage(
          count: cachedMeta.count,
          next: cachedMeta.next,
          previous: cachedMeta.previous,
          results: cachedDtos.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }
    }
    AppPerformanceMetrics.instance.recordCacheMiss("series_list");

    try {
      final key = '${nextUrl ?? "$page"}|$modifiedGt|$forceRefresh';
      return _coalesce(_seriesListInFlight, key, () async {
        final remotePage = nextUrl != null
            ? await _remoteDataSource.getSeriesList(
                nextUrl: Uri.parse(nextUrl),
                modifiedGt: modifiedGt,
                cancelToken: cancelToken,
              )
            : await _remoteDataSource.getSeriesList(
                page: page,
                modifiedGt: modifiedGt,
                cancelToken: cancelToken,
              );
        await _localDataSource.cacheSeriesListResults(
          remotePage.results,
          page: page,
          limit: limit,
          modifiedGt: modifiedGt,
          count: remotePage.count,
          next: remotePage.next,
          previous: remotePage.previous,
        );
        _upsertSeriesListStubs(remotePage.results);
        return SeriesListPage(
          count: remotePage.count,
          next: remotePage.next,
          previous: remotePage.previous,
          results: remotePage.results.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }, timeout: const Duration(seconds: 30));
    } catch (error) {
      if (_isCancelled(error)) rethrow;
      if (cachedDtos != null && cachedDtos.isNotEmpty && cachedMeta != null) {
        return SeriesListPage(
          count: cachedMeta.count,
          next: cachedMeta.next,
          previous: cachedMeta.previous,
          results: cachedDtos.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
        );
      }
      rethrow;
    }
  }

  Future<int> refreshSeriesListDelta({DateTime? modifiedGt}) {
    return runZoned(() async {
      var page = 1;
      var synced = 0;
      while (true) {
        final result = await getSeriesList(
          page: page,
          limit: metronDefaultPageSize,
          modifiedGt: modifiedGt,
          forceRefresh: true,
        );
        for (final item in result.results) {
          await getSeriesDetails(item.id, forceRefresh: true);
          synced++;
        }
        if (!result.hasNext) break;
        page++;
      }
      return synced;
    }, zoneValues: {backgroundZoneKey: true});
  }

  Future<void> refreshSeriesDetailsOlderThan(
    int seriesId,
    Duration maxAge,
  ) async {
    final cachedAt = await _localDataSource.getCachedSeriesDetailsCachedAt(
      seriesId,
    );
    if (cachedAt != null && _now().difference(cachedAt) < maxAge) return;
    await getSeriesDetails(seriesId, forceRefresh: true);
  }

  Future<SeriesDetails> getSeriesDetails(
    int seriesId, {
    bool forceRefresh = false,
  }) async {
    final cached = await _metronEntityDao.getSeries(seriesId);

    if (!forceRefresh && cached != null && cached.isFullyHydrated) {
      AppPerformanceMetrics.instance.recordCacheHit("series_details");
      return _seriesRowToEntity(cached);
    }

    final cachedJson = await _localDataSource.getCachedSeriesDetailsResponse(
      seriesId,
    );
    if (cachedJson != null && !forceRefresh) {
      final cachedAt = await _localDataSource.getCachedSeriesDetailsCachedAt(
        seriesId,
      );
      final now = _now();
      if (cachedAt != null &&
          MetronCachePolicies.seriesDetails.isFresh(cachedAt, now)) {
        AppPerformanceMetrics.instance.recordCacheHit(
          "series_details_response",
        );
        final dto = SeriesDetailsDto.fromJson(cachedJson);
        await _upsertSeriesDetails(dto);
        _indexSeriesName(dto.name);
        return dto.toEntity();
      }
    }

    AppPerformanceMetrics.instance.recordCacheMiss("series_details");

    try {
      final key = "$seriesId|$forceRefresh";
      return _coalesce(_seriesDetailsInFlight, key, () async {
        final response = await _remoteDataSource.getSeriesDetails(seriesId);
        if (response.statusCode == 304) {
          final cachedJson = await _localDataSource
              .getCachedSeriesDetailsResponse(seriesId);
          if (cachedJson != null) {
            await _localDataSource.cacheSeriesDetailsResponse(
              seriesId,
              cachedJson,
            );
            final dto = SeriesDetailsDto.fromJson(cachedJson);
            await _upsertSeriesDetails(dto);
            _indexSeriesName(dto.name);
            return dto.toEntity();
          }
          if (cached != null) {
            return _seriesRowToEntity(cached);
          }
          throw DioException(
            requestOptions: response.requestOptions,
            response: response,
            message: "304 Not Modified and no cached data available",
          );
        }
        final data = response.data as Map<String, dynamic>;
        final dto = SeriesDetailsDto.fromJson(data);
        if (!forceRefresh &&
            cached != null &&
            cached.isFullyHydrated &&
            cached.modified != null &&
            dto.modified != null &&
            cached.modified == dto.modified) {
          return _seriesRowToEntity(cached);
        }
        await _upsertSeriesDetails(dto);
        await _localDataSource.cacheSeriesDetailsResponse(seriesId, data);
        _indexSeriesName(dto.name);
        return dto.toEntity();
      }, timeout: const Duration(seconds: 30));
    } catch (e) {
      final cachedJson = await _localDataSource.getCachedSeriesDetailsResponse(
        seriesId,
      );
      if (cachedJson != null) {
        final dto = SeriesDetailsDto.fromJson(cachedJson);
        if (!forceRefresh &&
            cached != null &&
            cached.isFullyHydrated &&
            cached.modified != null &&
            dto.modified != null &&
            cached.modified == dto.modified) {
          return _seriesRowToEntity(cached);
        }
        await _upsertSeriesDetails(dto);
        _indexSeriesName(dto.name);
        return dto.toEntity();
      }
      if (cached != null) {
        return _seriesRowToEntity(cached);
      }
      AppLogger.error("Failed to fetch series details", error: e);
      rethrow;
    }
  }

  Future<SeriesIssueListPage> getSeriesIssueList(
    int seriesId, {
    String? nextUrl,
    int page = 1,
    int limit = metronDefaultPageSize,
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    final isDateFiltered = storeDateGte != null || storeDateLte != null;
    if (!forceRefresh) {
      final cachedDtos = await _localDataSource.getSeriesIssueListResults(
        seriesId,
        page: page,
        limit: limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      );
      final cachedAt = await _localDataSource.getSeriesIssueListResultsCachedAt(
        seriesId,
        page: page,
        limit: limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      );
      final cachedMeta = await _localDataSource.getSeriesIssueListResultsMeta(
        seriesId,
        page: page,
        limit: limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      );

      if (cachedDtos != null && cachedDtos.isNotEmpty) {
        final isFresh =
            cachedAt != null &&
            MetronCachePolicies.seriesIssueList.isFresh(cachedAt, _now());
        if (!isFresh) {
          _refreshInBackground(
            task: () async {
              final remotePage = nextUrl != null
                  ? await _remoteDataSource.getSeriesIssueList(
                      seriesId,
                      nextUrl: Uri.parse(nextUrl),
                      ordering: ordering,
                      storeDateGte: storeDateGte,
                      storeDateLte: storeDateLte,
                      cancelToken: cancelToken,
                    )
                  : await _remoteDataSource.getSeriesIssueList(
                      seriesId,
                      page: page,
                      ordering: ordering,
                      storeDateGte: storeDateGte,
                      storeDateLte: storeDateLte,
                      cancelToken: cancelToken,
                    );
              if (_isValidIssueListPage(
                count: remotePage.count,
                resultCount: remotePage.results.length,
              )) {
                await _localDataSource.cacheSeriesIssueListResults(
                  seriesId,
                  remotePage.results,
                  page: page,
                  limit: limit,
                  count: remotePage.count,
                  next: remotePage.next,
                  previous: remotePage.previous,
                  ordering: ordering,
                  storeDateGte: storeDateGte,
                  storeDateLte: storeDateLte,
                );
              }
              _upsertIssueListStubs(remotePage.results);
              _indexSeriesNamesFromIssueList(remotePage.results);
            },
            cacheKey:
                'series_issue_list:$seriesId:${nextUrl ?? "$page"}|$ordering|$storeDateGte|$storeDateLte',
            cooldown: MetronCachePolicies.seriesIssueList.refreshCooldown,
          );
        }
        if (cachedMeta != null) {
          if (!isDateFiltered) _rememberIssueCount(seriesId, cachedMeta.count);
          return SeriesIssueListPage(
            count: cachedMeta.count,
            next: cachedMeta.next,
            previous: cachedMeta.previous,
            results: cachedDtos.map((entry) => entry.toEntity()).toList(),
            currentPage: page,
            realPageSize: _issuePageSize(
              resultCount: cachedDtos.length,
              hasNext: cachedMeta.next != null,
            ),
          );
        }
      }
    }

    try {
      final key =
          '$seriesId|${nextUrl ?? "$page"}|$forceRefresh|$limit|$ordering|${storeDateGte?.millisecondsSinceEpoch}|${storeDateLte?.millisecondsSinceEpoch}';
      return _coalesce(_seriesIssueListInFlight, key, () async {
        final remotePage = nextUrl != null
            ? await _remoteDataSource.getSeriesIssueList(
                seriesId,
                nextUrl: Uri.parse(nextUrl),
                ordering: ordering,
                storeDateGte: storeDateGte,
                storeDateLte: storeDateLte,
                cancelToken: cancelToken,
              )
            : await _remoteDataSource.getSeriesIssueList(
                seriesId,
                page: page,
                ordering: ordering,
                storeDateGte: storeDateGte,
                storeDateLte: storeDateLte,
                cancelToken: cancelToken,
              );
        if (_isValidIssueListPage(
          count: remotePage.count,
          resultCount: remotePage.results.length,
        )) {
          await _localDataSource.cacheSeriesIssueListResults(
            seriesId,
            remotePage.results,
            page: page,
            limit: limit,
            count: remotePage.count,
            next: remotePage.next,
            previous: remotePage.previous,
            ordering: ordering,
            storeDateGte: storeDateGte,
            storeDateLte: storeDateLte,
          );
        }
        _upsertIssueListStubs(remotePage.results);
        _indexSeriesNamesFromIssueList(remotePage.results);
        if (!isDateFiltered) _rememberIssueCount(seriesId, remotePage.count);
        return SeriesIssueListPage(
          count: remotePage.count,
          next: remotePage.next,
          previous: remotePage.previous,
          results: remotePage.results.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
          realPageSize: _issuePageSize(
            resultCount: remotePage.results.length,
            hasNext: remotePage.next != null,
          ),
        );
      }, timeout: const Duration(seconds: 30));
    } catch (error) {
      if (_isCancelled(error)) rethrow;
      final cachedDtos = await _localDataSource.getSeriesIssueListResults(
        seriesId,
        page: page,
        limit: limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      );
      final cachedMeta = await _localDataSource.getSeriesIssueListResultsMeta(
        seriesId,
        page: page,
        limit: limit,
        ordering: ordering,
        storeDateGte: storeDateGte,
        storeDateLte: storeDateLte,
      );
      if (cachedDtos != null && cachedDtos.isNotEmpty && cachedMeta != null) {
        if (error is DioException && error.response?.statusCode == 304) {
          await _localDataSource.cacheSeriesIssueListResults(
            seriesId,
            cachedDtos,
            page: page,
            limit: limit,
            count: cachedMeta.count,
            next: cachedMeta.next,
            previous: cachedMeta.previous,
            ordering: ordering,
            storeDateGte: storeDateGte,
            storeDateLte: storeDateLte,
          );
        }
        return SeriesIssueListPage(
          count: cachedMeta.count,
          next: cachedMeta.next,
          previous: cachedMeta.previous,
          results: cachedDtos.map((entry) => entry.toEntity()).toList(),
          currentPage: page,
          realPageSize: _issuePageSize(
            resultCount: cachedDtos.length,
            hasNext: cachedMeta.next != null,
          ),
        );
      }
      rethrow;
    }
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
        await _metronEntityDao.upsertSeries(
          MetronSeriesCompanion(
            id: Value(associated.id),
            name: Value(associated.series),
            isFullyHydrated: const Value(false),
          ),
        );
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
