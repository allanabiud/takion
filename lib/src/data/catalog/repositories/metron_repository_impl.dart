import "dart:async";
import "dart:collection";
import "dart:convert";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/domain/common/series_format.dart";
import "package:dio/dio.dart";
import "package:drift/drift.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/cache/cache_policy.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/rate_limit_interceptor.dart"
    show backgroundZoneKey;
import "package:takion/src/core/performance/performance_metrics.dart";
import "package:takion/src/core/utils/json_utils.dart";
import "package:takion/src/data/catalog/datasources/local/metron_local_data_source.dart";
import "package:takion/src/data/catalog/datasources/local/metron_page_cache_keys.dart";
import "package:takion/src/data/catalog/datasources/local/paged_local_cache.dart";
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source.dart";
import "package:takion/src/data/catalog/datasources/local/series_name_index.dart";
import "package:takion/src/data/common/drift/database.dart"
    hide MetronReadingList, MetronReadingListItem, SeriesNameIndex;
import "package:takion/src/data/common/drift/daos/junction_dao.dart";
import "package:takion/src/data/common/drift/daos/metron_entity_dao.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/reading_list/dto/dto.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";

part "metron_repository_impl_releases.dart";
part "metron_repository_impl_issues.dart";
part "metron_repository_impl_series.dart";
part "metron_repository_impl_characters.dart";
part "metron_repository_impl_creators.dart";
part "metron_repository_impl_universes.dart";
part "metron_repository_impl_imprints.dart";
part "metron_repository_impl_teams.dart";
part "metron_repository_impl_publishers.dart";
part "metron_repository_impl_arcs.dart";
part "metron_repository_impl_reading_lists.dart";

mixin _RepositoryState {
  MetronRemoteDataSource get _remote;
  MetronLocalDataSource get _local;
  MetronEntityDao get _metronEntityDao;
  JunctionDao get _junctionDao;
  SeriesNameIndex get _seriesNameIndex;
  DateTime Function() get _now;

  static const _requestTimeout = Duration(seconds: 30);
  static const _maxBackgroundRefreshes = 2;

  final Map<String, Future<Object?>> _inFlight = {};

  /// The publisher group of each series found while the app runs, so that a
  /// page grouped again does not read the lists again.
  final Map<int, String> _publisherGroups = {};

  /// The series of each week that are of none of the main publishers, by
  /// [MetronPageCacheKeys.publisherWeek] without a publisher.
  final Map<String, Set<int>> _otherPublisherSeries = {};
  final Map<String, DateTime> _lastBackgroundRefresh = {};
  int _backgroundRefreshes = 0;

  /// Loads a page of a list: the stored one while it is fresh, and otherwise
  /// Metron's. An old page is shown at once and replaced in the background.
  ///
  /// Without a connection the stored page is the answer, whatever its age,
  /// unless the user asked for a new one with [forceRefresh].
  Future<CatalogPage<E>> _page<D, E>({
    required PagedLocalCache<D> cache,
    required String key,
    required CachePolicy policy,
    required Future<PagedResponseDto<D>> Function(CancelToken? cancelToken)
    fetch,
    required E Function(D dto) toEntity,
    required bool forceRefresh,
    int page = 1,
    CancelToken? cancelToken,
    Future<void> Function(PagedResponseDto<D> response)? onFetched,
  }) async {
    Future<PagedResponseDto<D>> load(CancelToken? cancelToken) async {
      final response = await fetch(cancelToken);
      // No results but a count means that the page does not exist. Storing it
      // would keep the list empty.
      if (response.results.isNotEmpty || response.count == 0) {
        await cache.store(key, response);
      }
      await onFetched?.call(response);
      return response;
    }

    CatalogPage<E> toPage(PagedResponseDto<D> response) => CatalogPage(
      count: response.count,
      next: response.next,
      previous: response.previous,
      results: response.results.map(toEntity).toList(),
      currentPage: page,
      realPageSize: response.next != null && response.results.isNotEmpty
          ? response.results.length
          : null,
    );

    final requestKey = "${cache.name}|$key";
    final stored = await cache.read(key);
    if (stored != null && !forceRefresh) {
      final cachedAt = stored.cachedAt;
      final isFresh = cachedAt != null && policy.isFresh(cachedAt, _now());
      if (isFresh || stored.page.results.isNotEmpty) {
        if (!isFresh) {
          _refreshInBackground(
            task: () => load(null),
            key: requestKey,
            cooldown: policy.refreshCooldown,
          );
        }
        AppPerformanceMetrics.instance.recordCacheHit(cache.name);
        return toPage(stored.page);
      }
    }

    AppPerformanceMetrics.instance.recordCacheMiss(cache.name);
    try {
      return toPage(
        await _once("$requestKey|$forceRefresh", () => load(cancelToken)),
      );
    } catch (error) {
      if (stored == null || forceRefresh || _isCancelled(error)) rethrow;
      return toPage(stored.page);
    }
  }

  /// Follows a list to its end, for lists that are only useful when complete.
  Future<PagedResponseDto<D>> _allPages<D>(
    Future<PagedResponseDto<D>> Function(int page) fetch, {
    required int maxPages,
  }) async {
    final results = <D>[];
    var count = 0;
    for (var page = 1; page <= maxPages; page++) {
      final response = await fetch(page);
      results.addAll(response.results);
      count = response.count;
      if (response.next == null || response.results.isEmpty) break;
    }
    return PagedResponseDto(count: count, results: results);
  }

  /// Loads the details of one entry. Once stored they are kept, until the user
  /// asks for new ones with [forceRefresh].
  Future<E> _details<R, D, E>({
    required String name,
    required int id,
    required bool forceRefresh,
    required CachePolicy policy,
    required DetailsLocalCache? cache,
    required Future<R?> Function(int id) getRow,
    required bool Function(R row) isComplete,
    required FutureOr<E> Function(R row) fromRow,
    required Future<Response<dynamic>> Function(int id) fetch,
    required D Function(Map<String, dynamic> json) parse,
    required Future<void> Function(D dto) store,
    required FutureOr<E> Function(D dto) fromDto,
  }) async {
    Future<E> storeJson(Map<String, dynamic> json) async {
      final dto = parse(json);
      await store(dto);
      return fromDto(dto);
    }

    final row = await getRow(id);
    if (!forceRefresh) {
      if (row != null && isComplete(row)) {
        AppPerformanceMetrics.instance.recordCacheHit(name);
        return fromRow(row);
      }
      final cachedAt = await cache?.cachedAt(id);
      if (cachedAt != null && policy.isFresh(cachedAt, _now())) {
        if (await cache?.read(id) case final json?) {
          AppPerformanceMetrics.instance.recordCacheHit("${name}_response");
          return storeJson(json);
        }
      }
    }

    AppPerformanceMetrics.instance.recordCacheMiss(name);
    try {
      return await _once("$name|$id|$forceRefresh", () async {
        // Not modified comes with the stored answer already filled in.
        final json = jsonToMap((await fetch(id)).data);
        if (json.isEmpty) throw StateError("No details for $name $id");
        final entity = await storeJson(json);
        await cache?.store(id, json);
        return entity;
      });
    } catch (error) {
      if (forceRefresh || _isCancelled(error)) rethrow;
      if (await cache?.read(id) case final json?) return storeJson(json);
      if (row != null) return fromRow(row);
      AppLogger.error("Failed to fetch $name $id", error: error);
      rethrow;
    }
  }

  /// Shares one request between everyone who asks for the same thing at once.
  Future<T> _once<T>(String key, Future<T> Function() load) async {
    if (_inFlight[key] case final Future<T> running) {
      try {
        return await running;
      } catch (error) {
        // The one who asked first left, which does not concern the others.
        if (!_isCancelled(error)) rethrow;
      }
    }
    final future = load().timeout(_requestTimeout);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[key], future)) _inFlight.remove(key);
    }
  }

  bool _isCancelled(Object error) =>
      error is DioException && error.type == DioExceptionType.cancel;

  void _refreshInBackground({
    required Future<void> Function() task,
    required String key,
    required Duration cooldown,
  }) {
    final now = _now();
    final last = _lastBackgroundRefresh[key];
    if (last != null && now.difference(last) < cooldown) return;
    if (_backgroundRefreshes >= _maxBackgroundRefreshes) return;

    _lastBackgroundRefresh[key] = now;
    _backgroundRefreshes++;
    unawaited(
      runZoned(() async {
        try {
          await task();
        } catch (error) {
          AppLogger.debug("Background refresh failed for $key", error: error);
        } finally {
          _backgroundRefreshes--;
        }
      }, zoneValues: {backgroundZoneKey: true}),
    );
  }

  void _indexSeriesNames(Iterable<String?> names) {
    for (final name in {
      for (final name in names)
        if (name != null) withoutFormat(name.trim()),
    }) {
      if (name.isNotEmpty) unawaited(_seriesNameIndex.add(name));
    }
  }

  Future<void> _onIssuesFetched(PagedResponseDto<IssueListDto> response) async {
    _indexSeriesNames(response.results.map((issue) => issue.series?.name));
    await _addSubscribedToPullList([
      for (final issue in response.results)
        (
          issueId: issue.id,
          seriesId: issue.series?.id,
          date: issue.storeDate ?? issue.coverDate,
        ),
    ]);
  }

  Future<void> _onSeriesFetched(
    PagedResponseDto<SeriesListDto> response,
  ) async => _indexSeriesNames(response.results.map((series) => series.series));

  /// Adds issues of subscribed series to the pull list as soon as they are
  /// seen, instead of with the next check of the subscriptions.
  Future<void> _addSubscribedToPullList(
    List<({int issueId, int? seriesId, String? date})> issues,
  ) async {
    final seriesIds = {for (final issue in issues) ?issue.seriesId};
    if (seriesIds.isEmpty) return;
    try {
      final database = _metronEntityDao.attachedDatabase;
      final subscriptions = await database.subscriptionDao.getBySeriesIds(
        seriesIds.toList(),
      );
      final wanted = {
        for (final subscription in subscriptions)
          if (subscription.isActive && subscription.autoAddPull)
            subscription.metronSeriesId,
      };
      if (wanted.isEmpty) return;
      await database.pullListDao.upsertSubscriptionEntries([
        for (final issue in issues)
          if (issue.seriesId case final seriesId?
              when wanted.contains(seriesId))
            (
              metronSeriesId: seriesId,
              metronIssueId: issue.issueId,
              releaseDate: DateTime.tryParse(issue.date ?? ""),
            ),
      ]);
    } catch (error) {
      AppLogger.warning("Could not add to the pull list", error: error);
    }
  }
}

class MetronRepositoryImpl
    with
        _RepositoryState,
        _ReleasesRepositoryMixin,
        _IssuesRepositoryMixin,
        _SeriesRepositoryMixin,
        _CharactersRepositoryMixin,
        _CreatorsRepositoryMixin,
        _UniversesRepositoryMixin,
        _ImprintsRepositoryMixin,
        _TeamsRepositoryMixin,
        _PublishersRepositoryMixin,
        _ArcsRepositoryMixin,
        _ReadingListsRepositoryMixin
    implements CatalogRepository {
  MetronRepositoryImpl(
    this._remote,
    this._local,
    this._metronEntityDao,
    this._junctionDao,
    this._seriesNameIndex, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  @override
  final MetronRemoteDataSource _remote;
  @override
  final MetronLocalDataSource _local;
  @override
  final MetronEntityDao _metronEntityDao;
  @override
  final JunctionDao _junctionDao;
  @override
  final SeriesNameIndex _seriesNameIndex;
  @override
  final DateTime Function() _now;
}

class _AsyncConcurrencyGate {
  _AsyncConcurrencyGate(this.maxConcurrent);

  final int maxConcurrent;
  int _active = 0;
  final Queue<Completer<void>> _queue = Queue<Completer<void>>();

  Future<void> acquire() async {
    if (_active < maxConcurrent) {
      _active++;
      return;
    }
    final waiter = Completer<void>();
    _queue.add(waiter);
    await waiter.future;
    _active++;
  }

  void release() {
    if (_active > 0) _active--;
    if (_queue.isNotEmpty) {
      final next = _queue.removeFirst();
      if (!next.isCompleted) {
        next.complete();
      }
    }
  }
}
