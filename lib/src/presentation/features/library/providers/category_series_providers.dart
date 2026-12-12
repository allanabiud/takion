import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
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

final collectedSeriesProvider =
    FutureProvider.autoDispose<List<CategorySeriesSummary>>((ref) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      await ref.watch(allLibraryItemsProvider.future);
      await ref.watch(unnamedSeriesProvider.future);
      final dao = ref.read(driftDatabaseProvider).libraryItemDao;
      final rows = await dao.getSeriesSummariesByCategory(
        ownershipStatus: "owned",
      );
      final result = rows.map((r) {
        return CategorySeriesSummary(
          seriesId: r.seriesId,
          seriesName: r.seriesName,
          volume: r.volume,
          yearBegan: r.yearBegan,
          coverImage: r.computedCoverUrl,
          categoryCount: r.categoryCount,
          items: const [],
          issueCount: r.issueCount,
        );
      }).toList();
      timer = Timer(const Duration(minutes: 5), link.close);
      return result;
    });

final readSeriesProvider =
    FutureProvider.autoDispose<List<CategorySeriesSummary>>((ref) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      await ref.watch(allLibraryItemsProvider.future);
      await ref.watch(unnamedSeriesProvider.future);
      final dao = ref.read(driftDatabaseProvider).libraryItemDao;
      final rows = await dao.getSeriesSummariesByCategory(isRead: true);
      final result = rows.map((r) {
        return CategorySeriesSummary(
          seriesId: r.seriesId,
          seriesName: r.seriesName,
          volume: r.volume,
          yearBegan: r.yearBegan,
          coverImage: r.computedCoverUrl,
          categoryCount: r.categoryCount,
          items: const [],
          issueCount: r.issueCount,
        );
      }).toList();
      timer = Timer(const Duration(minutes: 5), link.close);
      return result;
    });

final allWishlistItemsStreamProvider = StreamProvider<List>((ref) {
  return ref.watch(driftDatabaseProvider).wishlistDao.watchAll();
});

final wishlistSeriesProvider =
    FutureProvider.autoDispose<List<CategorySeriesSummary>>((ref) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      await ref.watch(allWishlistItemsStreamProvider.future);
      await ref.watch(unnamedSeriesProvider.future);
      final db = ref.read(driftDatabaseProvider);
      final rows = await db.wishlistDao.getSeriesSummaries();
      final result = rows.map((r) {
        return CategorySeriesSummary(
          seriesId: r.seriesId,
          seriesName: r.seriesName,
          volume: r.volume,
          yearBegan: r.yearBegan,
          coverImage: r.computedCoverUrl,
          categoryCount: r.categoryCount,
          items: const [],
          issueCount: r.issueCount,
        );
      }).toList();
      timer = Timer(const Duration(minutes: 5), link.close);
      return result;
    });

final unreadSeriesProvider =
    FutureProvider.autoDispose<List<CategorySeriesSummary>>((ref) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      await ref.watch(allLibraryItemsProvider.future);
      await ref.watch(unnamedSeriesProvider.future);
      final dao = ref.read(driftDatabaseProvider).libraryItemDao;
      final rows = await dao.getSeriesSummariesByCategory(isRead: false);
      final result = rows.map((r) {
        return CategorySeriesSummary(
          seriesId: r.seriesId,
          seriesName: r.seriesName,
          volume: r.volume,
          yearBegan: r.yearBegan,
          coverImage: r.computedCoverUrl,
          categoryCount: r.categoryCount,
          items: const [],
          issueCount: r.issueCount,
        );
      }).toList();
      timer = Timer(const Duration(minutes: 5), link.close);
      return result;
    });

final unratedSeriesProvider =
    FutureProvider.autoDispose<List<CategorySeriesSummary>>((ref) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      await ref.watch(allLibraryItemsProvider.future);
      await ref.watch(unnamedSeriesProvider.future);
      final dao = ref.read(driftDatabaseProvider).libraryItemDao;
      final rows = await dao.getSeriesSummariesByCategory(isUnrated: true);
      final result = rows.map((r) {
        return CategorySeriesSummary(
          seriesId: r.seriesId,
          seriesName: r.seriesName,
          volume: r.volume,
          yearBegan: r.yearBegan,
          coverImage: r.computedCoverUrl,
          categoryCount: r.categoryCount,
          items: const [],
          issueCount: r.issueCount,
        );
      }).toList();
      timer = Timer(const Duration(minutes: 5), link.close);
      return result;
    });

final seriesByCategoryProvider = FutureProvider.autoDispose
    .family<List<CategorySeriesSummary>, String>((ref, category) {
      switch (category) {
        case "collected":
          return ref.watch(collectedSeriesProvider.future);
        case "read":
          return ref.watch(readSeriesProvider.future);
        case "wishlist":
          return ref.watch(wishlistSeriesProvider.future);
        case "unread":
          return ref.watch(unreadSeriesProvider.future);
        case "unrated":
          return ref.watch(unratedSeriesProvider.future);
        default:
          return Future.value(<CategorySeriesSummary>[]);
      }
    });

SortPreferenceContext _sortContextForCategory(String category) {
  switch (category) {
    case "collected":
      return SortPreferenceContext.libraryMyComics;
    case "read":
      return SortPreferenceContext.libraryRead;
    case "wishlist":
      return SortPreferenceContext.libraryWishlist;
    case "unread":
      return SortPreferenceContext.libraryUnread;
    case "unrated":
      return SortPreferenceContext.libraryUnrated;
    default:
      return SortPreferenceContext.libraryMyComics;
  }
}

typedef CategorySeriesView = ({
  List<SeriesList> series,
  Map<int, int> categoryCounts,
});

CategorySeriesView _buildSeriesView(
  List<CategorySeriesSummary> summaries,
  ContentSortOption sortOption,
) {
  final mapped = summaries.map((s) {
    return (
      series: SeriesList(
        id: s.seriesId,
        name: s.seriesName,
        volume: s.volume,
        yearBegan: s.yearBegan,
        issueCount: s.issueCount,
        coverImage: s.coverImage,
      ),
      categoryCount: s.categoryCount,
    );
  }).toList();
  final sortedResults = sortSeries(
    mapped.map((e) => e.series).toList(),
    sortOption,
  );
  final categoryCounts = <int, int>{
    for (final e in mapped) e.series.id: e.categoryCount,
  };
  return (series: sortedResults, categoryCounts: categoryCounts);
}

final sortedCategorySeriesViewProvider = FutureProvider.autoDispose
    .family<CategorySeriesView, String>((ref, category) async {
      final summaries = await ref.watch(
        seriesByCategoryProvider(category).future,
      );
      final sortOption = ref.watch(
        sortPreferenceForContextProvider(_sortContextForCategory(category)),
      );
      return _buildSeriesView(summaries, sortOption);
    });

final categorySeriesViewProvider = FutureProvider.autoDispose
    .family<CategorySeriesView, ({String category, String query})>((
      ref,
      arg,
    ) async {
      final view = await ref.watch(
        sortedCategorySeriesViewProvider(arg.category).future,
      );
      final query = arg.query.toLowerCase().trim();
      if (query.isEmpty) return view;
      final filtered = view.series
          .where((s) => s.name.toLowerCase().contains(query))
          .toList();
      return (series: filtered, categoryCounts: view.categoryCounts);
    });
