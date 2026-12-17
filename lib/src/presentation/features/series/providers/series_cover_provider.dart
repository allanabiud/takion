import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Fetches what a list is missing, such as the first page of issues for series
/// without a stored cover.
///
/// A long list can ask for many at once, so requests run a few at a time, in
/// the background, and are dropped if everything that asked scrolls away first.
/// [EntryLookupGuard] lets few of them through, so the rest wait for their turn
/// for as long as they are on screen.
class SeriesCoverFetcher {
  SeriesCoverFetcher(this._fetch);

  static const _maxConcurrent = 2;
  static const _maxAttempts = 3;
  static const _retryDelay = Duration(seconds: 45);

  final Future<void> Function(int seriesId) _fetch;
  final _waiting = <int>{};
  final _askers = <int, Set<Object>>{};
  final _active = <int>{};
  final _finished = <int>{};
  final _attempts = <int, int>{};
  final _retries = <int, Timer>{};
  final _finishing = <int, Completer<void>>{};
  Timer? _pause;
  bool _isDisposed = false;

  /// [asker] is whatever needs it, when more than one thing can.
  void request(int seriesId, [Object? asker]) {
    if (asker != null) (_askers[seriesId] ??= {}).add(asker);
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

  /// Like [request], and completes once the series has been fetched, given up
  /// or dropped.
  Future<void> fetch(int seriesId, [Object? asker]) async {
    if (_isDisposed || seriesId <= 0 || _finished.contains(seriesId)) return;
    final finishing = _finishing.putIfAbsent(seriesId, Completer<void>.new);
    request(seriesId, asker);
    await finishing.future;
  }

  void _finish(int seriesId) {
    _askers.remove(seriesId);
    _finished.add(seriesId);
    _finishing.remove(seriesId)?.complete();
  }

  /// Drops [seriesId] unless it has already started or another asker needs it.
  void cancel(int seriesId, [Object? asker]) {
    final askers = _askers[seriesId]?..remove(asker);
    if (askers != null && askers.isNotEmpty) return;
    _askers.remove(seriesId);
    _waiting.remove(seriesId);
    _retries.remove(seriesId)?.cancel();
    if (!_active.contains(seriesId)) _finishing.remove(seriesId)?.complete();
  }

  void _waitUntil(DateTime time) {
    if (_isDisposed) return;
    final wait = time.difference(DateTime.now()) + const Duration(seconds: 1);
    _pause?.cancel();
    _pause = Timer(wait.isNegative ? _retryDelay : wait, () {
      _pause = null;
      _startNext();
    });
  }

  void _startNext() {
    if (_pause != null) return;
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
      _finish(seriesId);
    } catch (e) {
      if (EntryLookupLimitException.of(e) case final limit?) {
        if (_finishing.containsKey(seriesId) || _askers[seriesId] != null) {
          _waiting.add(seriesId);
        }
        _waitUntil(limit.retryAt);
        return;
      }
      AppLogger.debug("Could not fetch a cover for series $seriesId", error: e);
      final attempts = (_attempts[seriesId] ?? 0) + 1;
      _attempts[seriesId] = attempts;
      if (attempts >= _maxAttempts) {
        _finish(seriesId);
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
    _pause?.cancel();
    _waiting.clear();
    for (final timer in _retries.values) {
      timer.cancel();
    }
    _retries.clear();
    _askers.clear();
    _finishing.clear();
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

/// The same for the details of single comics.
final issueDetailsFetcherProvider = Provider<SeriesCoverFetcher>((ref) {
  final repository = ref.watch(metronRepositoryProvider);
  final fetcher = SeriesCoverFetcher(repository.getIssueDetails);
  ref.onDispose(fetcher.dispose);
  return fetcher;
});

/// Emits [source], and asks for the series to be fetched while it has no value
/// and something on screen is showing it.
Stream<T?> _fetchingWhenMissing<T>(Ref ref, int seriesId, Stream<T?> source) {
  ref.keepAliveFor(const Duration(minutes: 2));
  final fetcher = ref.watch(seriesCoverFetcherProvider);
  final asker = Object();
  var isMissing = false;
  ref
    ..onCancel(() => fetcher.cancel(seriesId, asker))
    ..onResume(() {
      if (isMissing) fetcher.request(seriesId, asker);
    });

  return source.distinct().map((value) {
    isMissing = value == null;
    if (isMissing) fetcher.request(seriesId, asker);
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

/// The cover of one comic if one is stored, which never asks Metron.
final storedIssueCoverProvider = StreamProvider.autoDispose
    .family<String?, int>(
      (ref, issueId) => ref
          .watch(metronEntityDaoProvider)
          .watchIssue(issueId)
          .map((issue) => issue?.imageUrl)
          .distinct(),
    );

/// The stored covers of several comics, keyed by their IDs joined with
/// commas, so a list of them is one query rather than one for each.
final storedIssueCoversProvider = StreamProvider.autoDispose
    .family<Map<int, String>, String>(
      (ref, ids) => ref
          .watch(metronEntityDaoProvider)
          .watchIssueCovers([
            for (final id in ids.split(",")) ?int.tryParse(id),
          ])
          .distinct(_sameCovers),
    );

bool _sameCovers(Map<int, String> a, Map<int, String> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// A comic and, when it is known, its series.
typedef IssueCoverKey = ({int issueId, int? seriesId});

/// The stored cover of one comic, which updates as soon as one is stored.
///
/// A collection that was just synced has none, and neither do the comics of a
/// reading list. The series' first page is fetched then, which also supplies
/// the covers of the comics around it, and the comic itself only if it is not
/// on that page.
final issueCoverImageProvider = StreamProvider.autoDispose
    .family<String?, IssueCoverKey>((ref, key) {
      ref.keepAliveFor(const Duration(minutes: 2));
      final seriesFetcher = ref.watch(seriesCoverFetcherProvider);
      final issueFetcher = ref.watch(issueDetailsFetcherProvider);
      final dao = ref.watch(metronEntityDaoProvider);
      final seriesId = key.seriesId ?? 0;
      final asker = Object();
      var isShown = true;
      var isAsking = false;
      String? cover;

      String? usable(String? url) =>
          url == null || url.trim().isEmpty ? null : url;

      Future<void> fetchMissing() async {
        if (isAsking || cover != null) return;
        isAsking = true;
        try {
          await seriesFetcher.fetch(seriesId, asker);
          if (!isShown || !ref.mounted) return;
          final stored = await dao.getIssue(key.issueId);
          if (usable(stored?.imageUrl) != null || !isShown || !ref.mounted) {
            return;
          }
          await issueFetcher.fetch(key.issueId, asker);
        } finally {
          isAsking = false;
        }
      }

      ref
        ..onCancel(() {
          isShown = false;
          seriesFetcher.cancel(seriesId, asker);
          issueFetcher.cancel(key.issueId, asker);
        })
        ..onResume(() {
          isShown = true;
          unawaited(fetchMissing());
        });

      return dao
          .watchIssue(key.issueId)
          .map((issue) => usable(issue?.imageUrl))
          .distinct()
          .map((url) {
            cover = url;
            if (url == null) unawaited(fetchMissing());
            return url;
          });
    });

/// [known] if it is a picture, or else the comic's stored cover, fetched when
/// there is none.
String? watchIssueCover(
  WidgetRef ref, {
  required String? known,
  required int? issueId,
  int? seriesId,
}) {
  if (known != null && known.trim().isNotEmpty) return known;
  if (issueId == null || issueId <= 0) return null;
  return ref
      .watch(issueCoverImageProvider((issueId: issueId, seriesId: seriesId)))
      .value;
}
