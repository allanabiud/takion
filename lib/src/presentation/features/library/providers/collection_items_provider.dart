import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/library_items_serialization.dart";
import "package:takion/src/presentation/providers/providers.dart";

final libraryItemsStreamProvider = StreamProvider<List<LibraryItem>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchItems();
});

final allLibraryItemsProvider = libraryItemsStreamProvider;

final allCollectionItemsProvider =
    StreamProvider.autoDispose<List<CollectionItem>>((ref) {
      final stream = ref
          .watch(driftDatabaseProvider)
          .libraryItemDao
          .watchHydratedItems();
      return stream.map((rows) {
        final backfill = <int, double>{};
        final items = rows
            .map((r) => hydratedRowToCollectionItem(r, priceBackfill: backfill))
            .where(
              (item) =>
                  item.quantity > 0 ||
                  item.isRead ||
                  item.ownershipStatus == LibraryOwnershipStatus.wishlist,
            )
            .toList();
        if (backfill.isNotEmpty) {
          schedulePriceBackfill(ref, backfill);
        }
        return items;
      });
    });

/// The library items of one series, without loading the rest of the library.
final seriesCollectionItemsProvider = StreamProvider.autoDispose
    .family<List<CollectionItem>, int>((ref, seriesId) {
      return ref
          .watch(driftDatabaseProvider)
          .libraryItemDao
          .watchHydratedItems(seriesId: seriesId)
          .map(
            (rows) => [
              for (final row in rows) hydratedRowToCollectionItem(row),
            ],
          );
    });

final wishlistCollectionItemsProvider =
    StreamProvider.autoDispose<List<CollectionItem>>((ref) {
      final db = ref.watch(driftDatabaseProvider);
      return db.wishlistDao.watchAll().map((rows) {
        return rows.map((w) {
          return CollectionItem(
            id: w.issueId,
            quantity: 0,
            ownershipStatus: LibraryOwnershipStatus.wishlist,
            syncStatus: w.syncStatus,
            issue: CollectionIssueRef(
              id: w.issueId,
              number: w.issueNumber,
              image: w.imageUrl,
              coverDate: w.coverDate,
              storeDate: w.storeDate,
              series: CollectionIssueSeriesRef(
                id: w.seriesId,
                name: w.seriesName,
                volume: w.seriesVolume,
                yearBegan: w.seriesYearBegan,
              ),
            ),
          );
        }).toList();
      });
    });
