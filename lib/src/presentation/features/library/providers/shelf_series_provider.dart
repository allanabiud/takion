import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/data/common/drift/daos/library_item_dao.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Series in the library that have no name stored, which the lists watch to
/// show names once they arrive. Looks up a few at a time.
final unnamedSeriesProvider = StreamProvider.autoDispose<List<int>>((ref) {
  final fetcher = ref.watch(seriesCoverFetcherProvider);
  return ref
      .watch(driftDatabaseProvider)
      .libraryItemDao
      .watchUnnamedSeriesIds()
      .map((seriesIds) {
        seriesIds.take(20).forEach(fetcher.request);
        return seriesIds;
      });
});

/// The series with comics on a shelf of the library or on the wishlist.
final shelfSeriesProvider = FutureProvider.autoDispose
    .family<List<SeriesSummaryDataRow>, Shelf>((ref, shelf) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      final db = ref.watch(driftDatabaseProvider);
      if (shelf == Shelf.wishlist) {
        await ref.watch(_wishlistItemsProvider.future);
      } else {
        await ref.watch(allLibraryItemsProvider.future);
      }
      await ref.watch(unnamedSeriesProvider.future);
      final series = shelf == Shelf.wishlist
          ? await db.wishlistDao.getSeriesSummaries()
          : await db.libraryItemDao.getSeriesSummaries(shelf);
      timer = Timer(const Duration(minutes: 5), link.close);
      return series;
    });

final _wishlistItemsProvider = StreamProvider.autoDispose<void>(
  (ref) => ref.watch(driftDatabaseProvider).wishlistDao.watchAll(),
);

SortPreferenceContext _sortContextOf(Shelf shelf) => switch (shelf) {
  Shelf.read => SortPreferenceContext.libraryRead,
  Shelf.wishlist => SortPreferenceContext.libraryWishlist,
  Shelf.unread => SortPreferenceContext.libraryUnread,
  Shelf.unrated => SortPreferenceContext.libraryUnrated,
  _ => SortPreferenceContext.libraryMyComics,
};

typedef ShelfSeriesView = ({
  List<SeriesList> series,

  /// For each series how many comics the page is about, out of how many in
  /// the library.
  Map<int, ({int count, int library})> counts,
});

final _sortedShelfSeriesProvider = FutureProvider.autoDispose
    .family<ShelfSeriesView, Shelf>((ref, shelf) async {
      final rows = await ref.watch(shelfSeriesProvider(shelf).future);
      final sortOption = ref.watch(
        sortPreferenceForContextProvider(_sortContextOf(shelf)),
      );
      return (
        series: sortSeries([
          for (final row in rows)
            SeriesList(
              id: row.seriesId,
              name: row.seriesName,
              volume: row.volume,
              yearBegan: row.yearBegan,
              issueCount: row.issueCount,
              coverImage: row.computedCoverUrl,
            ),
        ], sortOption),
        counts: {
          for (final row in rows)
            row.seriesId: (count: row.categoryCount, library: row.libraryCount),
        },
      );
    });

final shelfSeriesViewProvider = FutureProvider.autoDispose
    .family<ShelfSeriesView, ({Shelf shelf, String query})>((ref, arg) async {
      final view = await ref.watch(
        _sortedShelfSeriesProvider(arg.shelf).future,
      );
      final query = arg.query.toLowerCase().trim();
      if (query.isEmpty) return view;
      return (
        series: [
          for (final series in view.series)
            if (series.name.toLowerCase().contains(query)) series,
        ],
        counts: view.counts,
      );
    });
