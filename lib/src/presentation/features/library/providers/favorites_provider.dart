import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/core/logging/app_logger.dart";

final favoriteSeriesListProvider = StreamProvider<List<FavoriteSeries>>((ref) {
  return ref.watch(favoritesRepositoryProvider).watchSeries();
});

final favoriteSeriesIdsSetProvider = Provider<Set<int>>((ref) {
  final favoritesAsync = ref.watch(favoriteSeriesListProvider);
  return favoritesAsync.maybeWhen(
    data: (list) => list.map((f) => f.metronSeriesId).toSet(),
    orElse: () => const <int>{},
  );
});

/// Loads favorites from the local database in one go, and asks Metron about a
/// few of those that have never been stored. The others follow another time.
Future<List<T>> _loadFavorites<T>({
  required String label,
  required List<int> ids,
  required Future<Map<int, T>> Function(List<int> ids) local,
  required Future<T> Function(int id) remote,
}) async {
  final found = Map.of(await local(ids));
  final missing = [
    for (final id in ids)
      if (!found.containsKey(id)) id,
  ];
  for (final id in missing.take(3)) {
    try {
      found[id] = await runZoned(
        () => remote(id),
        zoneValues: {backgroundZoneKey: true},
      );
    } catch (e) {
      AppLogger.warning("Failed to load $label favorite $id", error: e);
      if (EntryLookupLimitException.of(e) != null) break;
    }
  }
  return [for (final id in ids) ?found[id]];
}

final favoriteSeriesFullListProvider = FutureProvider<List<SeriesList>>((
  ref,
) async {
  final favorites = await ref.watch(favoriteSeriesListProvider.future);
  final repository = ref.watch(metronRepositoryProvider);

  return _loadFavorites(
    label: "series",
    ids: [for (final favorite in favorites) favorite.metronSeriesId],
    local: ref.watch(localCatalogRepositoryProvider).getSeriesByIds,
    remote: (id) async {
      final details = await repository.getSeriesDetails(id);
      return SeriesList(
        id: details.id,
        name: details.name,
        volume: details.volume,
        yearBegan: details.yearBegan,
        issueCount: details.issueCount,
        coverImage: details.image,
        modified: details.modified,
      );
    },
  );
});

final isSeriesFavoriteProvider = StreamProvider.family<bool, int>((
  ref,
  seriesId,
) {
  return ref.watch(favoritesRepositoryProvider).watchIsSeriesFavorite(seriesId);
});

final favoriteIssuesListProvider = StreamProvider<List<FavoriteIssue>>((ref) {
  return ref.watch(favoritesRepositoryProvider).watchIssues();
});

final favoriteIssueIdsProvider = StreamProvider<Set<int>>((ref) {
  return ref.watch(favoritesRepositoryProvider).watchIssueIds();
});

IssueList _favoriteIssue({
  required int id,
  required String number,
  required Series? series,
  required DateTime? coverDate,
  required DateTime? storeDate,
  required String? image,
  required DateTime? modified,
}) {
  final name = series?.name ?? "Issue";
  return IssueList(
    id: id,
    name: number.isEmpty ? name : "$name #$number",
    number: number,
    series: series,
    coverDate: coverDate,
    storeDate: storeDate,
    image: image,
    modified: modified,
  );
}

final favoriteIssuesFullListProvider = FutureProvider<List<IssueList>>((
  ref,
) async {
  final favorites = await ref.watch(favoriteIssuesListProvider.future);
  final repository = ref.watch(metronRepositoryProvider);
  final localCatalog = ref.watch(localCatalogRepositoryProvider);

  return _loadFavorites(
    label: "issue",
    ids: [for (final favorite in favorites) favorite.metronIssueId],
    local: (ids) async {
      final issues = await localCatalog.getIssuesByIds(ids);
      final seriesById = await localCatalog.getSeriesByIds(
        issues.values.map((issue) => issue.seriesId).nonNulls.toSet().toList(),
      );
      return issues.map((id, issue) {
        final series = seriesById[issue.seriesId];
        return MapEntry(
          id,
          _favoriteIssue(
            id: id,
            number: issue.number,
            series: series == null
                ? null
                : Series(
                    id: series.id,
                    name: series.name,
                    volume: series.volume,
                    yearBegan: series.yearBegan,
                  ),
            coverDate: issue.coverDate,
            storeDate: issue.storeDate,
            image: issue.imageUrl,
            modified: issue.modified,
          ),
        );
      });
    },
    remote: (id) async {
      final details = await repository.getIssueDetails(id);
      final series = details.series;
      return _favoriteIssue(
        id: details.id,
        number: details.number,
        series: series == null
            ? null
            : Series(
                id: series.id,
                name: series.name,
                volume: series.volume,
                yearBegan: series.yearBegan,
              ),
        coverDate: details.coverDate,
        storeDate: details.storeDate,
        image: details.image,
        modified: details.modified,
      );
    },
  );
});

final isIssueFavoriteProvider = StreamProvider.family<bool, int>((
  ref,
  issueId,
) {
  return ref.watch(favoritesRepositoryProvider).watchIsIssueFavorite(issueId);
});

final favoriteReadingListsListProvider =
    StreamProvider<List<FavoriteReadingList>>((ref) {
      return ref.watch(favoritesRepositoryProvider).watchReadingLists();
    });

final favoriteReadingListsFullListProvider =
    FutureProvider<List<LocalReadingList>>((ref) async {
      final favorites = await ref.watch(
        favoriteReadingListsListProvider.future,
      );
      final repository = ref.watch(localReadingListRepositoryProvider);

      final results = <LocalReadingList>[];
      for (final fav in favorites) {
        try {
          final list = await repository.getListById(fav.readingListId);
          if (list != null) {
            results.add(list);
          }
        } catch (e) {
          AppLogger.warning(
            "Failed to load reading list favorite details",
            error: e,
          );
        }
      }
      return results;
    });

final isReadingListFavoriteProvider = StreamProvider.family<bool, String>((
  ref,
  listId,
) {
  return ref
      .watch(favoritesRepositoryProvider)
      .watchIsReadingListFavorite(listId);
});

final favoriteCharactersListProvider = StreamProvider<List<FavoriteCharacter>>((
  ref,
) {
  return ref.watch(favoritesRepositoryProvider).watchCharacters();
});

final favoriteCharactersFullListProvider = FutureProvider<List<CharacterList>>((
  ref,
) async {
  final favorites = await ref.watch(favoriteCharactersListProvider.future);
  final repository = ref.watch(metronRepositoryProvider);
  final dao = ref.watch(metronEntityDaoProvider);

  return _loadFavorites(
    label: "character",
    ids: [for (final favorite in favorites) favorite.metronCharacterId],
    local: (ids) async => {
      for (final row in (await dao.getCharactersByIds(ids)).values)
        if (row.name.isNotEmpty)
          row.id: CharacterList(
            id: row.id,
            name: row.name,
            slug: "",
            modified: DateTime.tryParse(row.modified ?? ""),
          ),
    },
    remote: (id) async {
      final details = await repository.getCharacterDetails(id);
      return CharacterList(
        id: details.id,
        name: details.name,
        slug: details.slug,
        modified: details.modified,
      );
    },
  );
});

final isCharacterFavoriteProvider = StreamProvider.family<bool, int>((
  ref,
  characterId,
) {
  return ref
      .watch(favoritesRepositoryProvider)
      .watchIsCharacterFavorite(characterId);
});

final favoriteCreatorsListProvider = StreamProvider<List<FavoriteCreator>>((
  ref,
) {
  return ref.watch(favoritesRepositoryProvider).watchCreators();
});

final favoriteCreatorsFullListProvider = FutureProvider<List<CreatorList>>((
  ref,
) async {
  final favorites = await ref.watch(favoriteCreatorsListProvider.future);
  final repository = ref.watch(metronRepositoryProvider);

  return _loadFavorites(
    label: "creator",
    ids: [for (final favorite in favorites) favorite.metronCreatorId],
    local: ref.watch(localCatalogRepositoryProvider).getCreatorsByIds,
    remote: (id) async {
      final details = await repository.getCreatorDetails(id);
      return CreatorList(
        id: details.id,
        name: details.name,
        modified: details.modified,
      );
    },
  );
});

final isCreatorFavoriteProvider = StreamProvider.family<bool, int>((
  ref,
  creatorId,
) {
  return ref
      .watch(favoritesRepositoryProvider)
      .watchIsCreatorFavorite(creatorId);
});

/// How many favorites there are of every kind, or null until all are known.
/// Only reads what is stored.
final favoritesCountProvider = Provider<int?>((ref) {
  final counts = [
    ref.watch(favoriteSeriesListProvider).value?.length,
    ref.watch(favoriteIssuesListProvider).value?.length,
    ref.watch(favoriteReadingListsListProvider).value?.length,
    ref.watch(favoriteCharactersListProvider).value?.length,
    ref.watch(favoriteCreatorsListProvider).value?.length,
  ];
  if (counts.contains(null)) return null;
  return counts.fold<int>(0, (sum, count) => sum + count!);
});
