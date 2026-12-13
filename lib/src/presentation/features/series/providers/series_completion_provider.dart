import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// How many issues of each series are owned and read, for lists of series.
final seriesProgressProvider =
    StreamProvider.autoDispose<Map<int, ({int owned, int read})>>(
      (ref) =>
          ref.watch(driftDatabaseProvider).libraryItemDao.watchSeriesProgress(),
    );

final seriesOwnedCountProvider = StreamProvider.autoDispose.family<int, int>((
  ref,
  seriesId,
) {
  final db = ref.watch(driftDatabaseProvider);
  return db.libraryItemDao
      .watchBySeriesId(seriesId)
      .map((items) => items.where((i) => i.ownershipStatus == "owned").length);
});

final seriesReadCountProvider = StreamProvider.autoDispose.family<int, int>((
  ref,
  seriesId,
) {
  final db = ref.watch(driftDatabaseProvider);
  return db.libraryItemDao
      .watchBySeriesId(seriesId)
      .map((items) => items.where((i) => i.isRead).length);
});

final seriesWishlistCountProvider = StreamProvider.autoDispose.family<int, int>(
  (ref, seriesId) {
    final db = ref.watch(driftDatabaseProvider);
    return db.wishlistDao.watchBySeries(seriesId).map((items) => items.length);
  },
);
