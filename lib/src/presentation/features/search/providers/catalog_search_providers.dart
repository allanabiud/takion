import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

typedef SearchArgs = ({String query, int page});

typedef SearchMetron<T> =
    Future<CatalogPage<T>> Function(
      String query, {
      int page,
      int limit,
      CancelToken? cancelToken,
      bool forceRefresh,
    });

typedef SearchDevice<T> = Future<List<T>> Function(String query, {int limit});

/// Searches Metron, and adds what is already stored on the device. Without a
/// connection, what is on the device is all there is.
class CatalogSearch<T> extends AsyncNotifier<CatalogPage<T>> {
  CatalogSearch(
    this.args, {
    required SearchMetron<T> Function(CatalogRepository) onMetron,
    SearchDevice<T> Function(LocalCatalogRepository)? onDevice,
    int Function(T item)? idOf,
  }) : _onMetron = onMetron,
       _onDevice = onDevice,
       _idOf = idOf;

  final SearchArgs args;
  final SearchMetron<T> Function(CatalogRepository) _onMetron;
  final SearchDevice<T> Function(LocalCatalogRepository)? _onDevice;
  final int Function(T item)? _idOf;

  @override
  Future<CatalogPage<T>> build() async {
    if (args.query.trim().isEmpty) {
      return CatalogPage(results: const [], count: 0);
    }
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);

    // Only ask Metron once typing has stopped.
    await Future<void>.delayed(AppDurations.searchDebounce);
    if (!ref.mounted) return CatalogPage(results: const [], count: 0);

    final page = await _load(cancelToken: cancelToken);
    if (ref.mounted) ref.keepAliveFor(AppDurations.defaultKeepAlive);
    return page;
  }

  /// Asks Metron again, also when the results are stored.
  Future<void> refresh() async {
    if (args.query.trim().isEmpty) return;
    final page = await _load(forceRefresh: true);
    if (ref.mounted) state = AsyncData(page);
  }

  Future<CatalogPage<T>> _load({
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    // The later pages only continue what Metron found.
    final searchDevice = _onDevice?.call(
      ref.read(localCatalogRepositoryProvider),
    );
    final stored = searchDevice == null || args.page > 1
        ? <T>[]
        : await searchDevice(args.query, limit: metronDefaultPageSize);
    try {
      final found = await _onMetron(ref.read(catalogRepositoryProvider))(
        args.query,
        page: args.page,
        limit: metronDefaultPageSize,
        cancelToken: cancelToken,
        forceRefresh: forceRefresh,
      );
      final idOf = _idOf;
      if (stored.isEmpty || idOf == null) return found;

      final foundIds = {for (final item in found.results) idOf(item)};
      final results = [
        ...found.results,
        for (final item in stored)
          if (!foundIds.contains(idOf(item))) item,
      ];
      return CatalogPage(
        count: found.count > results.length ? found.count : results.length,
        results: results,
        currentPage: args.page,
        next: found.next,
        previous: found.previous,
        realPageSize: found.next == null ? null : found.results.length,
      );
    } catch (_) {
      if (stored.isEmpty || forceRefresh) rethrow;
      return CatalogPage(count: stored.length, results: stored);
    }
  }
}

final issueSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<IssueList>, CatalogPage<IssueList>, SearchArgs>(
      (args) => CatalogSearch(args, onMetron: (metron) => metron.searchIssues),
    );

final seriesSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<SeriesList>, CatalogPage<SeriesList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchSeries,
        onDevice: (device) => device.searchSeriesLocally,
        idOf: (item) => item.id,
      ),
    );

final characterSearchProvider = AsyncNotifierProvider.autoDispose
    .family<
      CatalogSearch<CharacterList>,
      CatalogPage<CharacterList>,
      SearchArgs
    >(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchCharacters,
        onDevice: (device) => device.searchCharactersLocally,
        idOf: (item) => item.id,
      ),
    );

final creatorSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<CreatorList>, CatalogPage<CreatorList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchCreators,
        onDevice: (device) => device.searchCreatorsLocally,
        idOf: (item) => item.id,
      ),
    );

final teamSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<TeamList>, CatalogPage<TeamList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchTeams,
        onDevice: (device) => device.searchTeamsLocally,
        idOf: (item) => item.id,
      ),
    );

final arcSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<ArcList>, CatalogPage<ArcList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchArcs,
        onDevice: (device) => device.searchArcsLocally,
        idOf: (item) => item.id,
      ),
    );

final universeSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<UniverseList>, CatalogPage<UniverseList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchUniverses,
        onDevice: (device) => device.searchUniversesLocally,
        idOf: (item) => item.id,
      ),
    );

final imprintSearchProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogSearch<ImprintList>, CatalogPage<ImprintList>, SearchArgs>(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchImprints,
        onDevice: (device) => device.searchImprintsLocally,
        idOf: (item) => item.id,
      ),
    );

final publisherSearchProvider = AsyncNotifierProvider.autoDispose
    .family<
      CatalogSearch<PublisherList>,
      CatalogPage<PublisherList>,
      SearchArgs
    >(
      (args) => CatalogSearch(
        args,
        onMetron: (metron) => metron.searchPublishers,
        onDevice: (device) => device.searchPublishersLocally,
        idOf: (item) => item.id,
      ),
    );
