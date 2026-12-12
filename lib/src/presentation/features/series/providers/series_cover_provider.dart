import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Fetches the first page of issues for series that have no cover or issue
/// count stored, which supplies both.
///
/// A long list can ask for many at once, so requests run a few at a time, in
/// the background, and are dropped if the series scrolls away first.
class SeriesCoverFetcher {
  SeriesCoverFetcher(this._fetch);

  static const _maxConcurrent = 2;
  static const _maxAttempts = 3;
  static const _retryDelay = Duration(seconds: 45);

  final Future<void> Function(int seriesId) _fetch;
  final _waiting = <int>{};
  final _active = <int>{};
  final _finished = <int>{};
  final _attempts = <int, int>{};
  final _retries = <int, Timer>{};
  bool _isDisposed = false;

  void request(int seriesId) {
    if (_isDisposed ||
        seriesId <= 0 ||
        _active.contains(seriesId) ||
        _finished.contains(seriesId) ||
        _retries.containsKey(seriesId)) {
      return;
    }
    _waiting.add(seriesId);
    _startNext();
  }

  /// Drops [seriesId] unless it has already started.
  void cancel(int seriesId) {
    _waiting.remove(seriesId);
    _retries.remove(seriesId)?.cancel();
  }

  void _startNext() {
    while (_active.length < _maxConcurrent && _waiting.isNotEmpty) {
      final seriesId = _waiting.first;
      _waiting.remove(seriesId);
      _active.add(seriesId);
      unawaited(_run(seriesId));
    }
  }

  Future<void> _run(int seriesId) async {
    try {
      await runZoned(
        () => _fetch(seriesId),
        zoneValues: {backgroundZoneKey: true},
      );
      _finished.add(seriesId);
    } catch (e) {
      AppLogger.debug("Could not fetch a cover for series $seriesId", error: e);
      final attempts = (_attempts[seriesId] ?? 0) + 1;
      _attempts[seriesId] = attempts;
      if (attempts >= _maxAttempts) {
        _finished.add(seriesId);
      } else if (!_isDisposed) {
        _retries[seriesId] = Timer(_retryDelay, () {
          _retries.remove(seriesId);
          request(seriesId);
        });
      }
    } finally {
      _active.remove(seriesId);
      if (!_isDisposed) _startNext();
    }
  }

  void dispose() {
    _isDisposed = true;
    _waiting.clear();
    for (final timer in _retries.values) {
      timer.cancel();
    }
    _retries.clear();
  }
}

final seriesCoverFetcherProvider = Provider<SeriesCoverFetcher>((ref) {
  final repository = ref.watch(metronRepositoryProvider);
  final fetcher = SeriesCoverFetcher(
    // The same request the series page makes, so opening it costs no more.
    repository.getSeriesIssueList,
  );
  ref.onDispose(fetcher.dispose);
  return fetcher;
});

/// Emits [source], and asks for the series to be fetched while it has no value
/// and something on screen is showing it.
Stream<T?> _fetchingWhenMissing<T>(Ref ref, int seriesId, Stream<T?> source) {
  ref.keepAliveFor(const Duration(minutes: 2));
  final fetcher = ref.watch(seriesCoverFetcherProvider);
  var isMissing = false;
  ref
    ..onCancel(() => fetcher.cancel(seriesId))
    ..onResume(() {
      if (isMissing) fetcher.request(seriesId);
    });

  return source.distinct().map((value) {
    isMissing = value == null;
    if (isMissing) fetcher.request(seriesId);
    return value;
  });
}

final seriesCoverImageProvider = StreamProvider.autoDispose
    .family<String?, int>(
      (ref, seriesId) => _fetchingWhenMissing(
        ref,
        seriesId,
        ref.watch(localCatalogRepositoryProvider).watchSeriesCoverUrl(seriesId),
      ),
    );

final cachedSeriesIssueCountProvider = StreamProvider.autoDispose
    .family<int?, int>(
      (ref, seriesId) => _fetchingWhenMissing(
        ref,
        seriesId,
        ref.watch(localCatalogRepositoryProvider).watchSeries(seriesId).map((
          series,
        ) {
          final count = series?.issueCount ?? 0;
          return count > 0 ? count : null;
        }),
      ),
    );
