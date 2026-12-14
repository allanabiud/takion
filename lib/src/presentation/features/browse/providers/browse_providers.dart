import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

/// What to list: everything, or with a [name] only what matches it.
typedef BrowseArgs = ({String name, int page});

typedef _List<T> =
    Future<CatalogPage<T>> Function({
      int page,
      CancelToken? cancelToken,
      bool forceRefresh,
    });

typedef _Search<T> =
    Future<CatalogPage<T>> Function(
      String query, {
      int page,
      CancelToken? cancelToken,
      bool forceRefresh,
    });

/// A page of everything Metron has of one kind.
class CatalogBrowse<T> extends AsyncNotifier<CatalogPage<T>> {
  CatalogBrowse(this.args, this._list, this._search);

  final BrowseArgs args;
  final _List<T> Function(CatalogRepository) _list;
  final _Search<T> Function(CatalogRepository) _search;

  @override
  Future<CatalogPage<T>> build() async {
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    final page = await _load(cancelToken: cancelToken);
    if (ref.mounted) ref.keepAliveFor(AppDurations.defaultKeepAlive);
    return page;
  }

  /// Asks Metron again, also when the page is stored.
  Future<void> refresh() async {
    final page = await _load(forceRefresh: true);
    if (ref.mounted) state = AsyncData(page);
  }

  Future<CatalogPage<T>> _load({
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) {
    final metron = ref.read(catalogRepositoryProvider);
    return args.name.isEmpty
        ? _list(metron)(
            page: args.page,
            cancelToken: cancelToken,
            forceRefresh: forceRefresh,
          )
        : _search(metron)(
            args.name,
            page: args.page,
            cancelToken: cancelToken,
            forceRefresh: forceRefresh,
          );
  }
}

final characterBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<
      CatalogBrowse<CharacterList>,
      CatalogPage<CharacterList>,
      BrowseArgs
    >(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getCharacterList,
        (metron) => metron.searchCharacters,
      ),
    );

final seriesBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<SeriesList>, CatalogPage<SeriesList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getSeriesList,
        (metron) => metron.searchSeries,
      ),
    );

final publisherBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<
      CatalogBrowse<PublisherList>,
      CatalogPage<PublisherList>,
      BrowseArgs
    >(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getPublisherList,
        (metron) => metron.searchPublishers,
      ),
    );

final teamBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<TeamList>, CatalogPage<TeamList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getTeamList,
        (metron) => metron.searchTeams,
      ),
    );

final arcBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<ArcList>, CatalogPage<ArcList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getArcList,
        (metron) => metron.searchArcs,
      ),
    );

final universeBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<UniverseList>, CatalogPage<UniverseList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getUniverseList,
        (metron) => metron.searchUniverses,
      ),
    );

final imprintBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<ImprintList>, CatalogPage<ImprintList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getImprintList,
        (metron) => metron.searchImprints,
      ),
    );

final creatorBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogBrowse<CreatorList>, CatalogPage<CreatorList>, BrowseArgs>(
      (args) => CatalogBrowse(
        args,
        (metron) => metron.getCreatorList,
        (metron) => metron.searchCreators,
      ),
    );
