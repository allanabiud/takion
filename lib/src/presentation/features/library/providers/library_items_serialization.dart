import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";

CollectionItem toCollectionItem(
  LibraryItem item,
  int? seriesId,
  String? seriesName,
  int? seriesVolume,
  int? seriesYearBegan,
  String issueNumber,
  String? issueImage,
  DateTime? coverDate,
  DateTime? storeDate,
  DateTime? modified,
) {
  return CollectionItem(
    id: item.id.hashCode,
    issue: CollectionIssueRef(
      id: item.metronIssueId,
      number: issueNumber,
      series: CollectionIssueSeriesRef(
        id: seriesId,
        name: (seriesName != null && seriesName.trim().isNotEmpty)
            ? seriesName.trim()
            : "",
        volume: seriesVolume,
        yearBegan: seriesYearBegan,
      ),
      image: issueImage,
      coverDate: coverDate,
      storeDate: storeDate,
      modified: modified,
    ),
    quantity: item.ownershipStatus == LibraryOwnershipStatus.owned
        ? item.quantityOwned
        : 0,
    bookFormat: item.format.name,
    grade: item.conditionGrade == null
        ? null
        : double.tryParse(item.conditionGrade!.trim()),
    purchaseDate: item.purchaseDate ?? item.acquiredOn,
    isRead: item.isRead,
    readCount: item.isRead ? 1 : 0,
    rating: item.rating,
    modified: item.updatedAt,
    ownershipStatus: item.ownershipStatus,
    pricePaid: item.pricePaid,
    firstReadAt: item.firstReadAt,
    acquiredOn: item.acquiredOn,
    notes: item.notes,
  );
}

CollectionItem hydratedRowToCollectionItem(
  dynamic row, {
  Map<int, double>? priceBackfill,
}) {
  final d = row.libraryItem;
  final issue = row.issue;
  final series = row.series;

  if (priceBackfill != null &&
      d.pricePaid == null &&
      issue != null &&
      issue.price != null) {
    final coverPrice = double.tryParse(issue.price!);
    if (coverPrice != null && coverPrice > 0) {
      priceBackfill[d.metronIssueId] = coverPrice;
    }
  }

  final domainItem = LibraryItem(
    id: d.id,
    userId: d.userId,
    metronIssueId: d.metronIssueId,
    metronSeriesId: d.metronSeriesId,
    ownershipStatus: d.ownershipStatus == "owned"
        ? LibraryOwnershipStatus.owned
        : (d.ownershipStatus == "wishlist"
              ? LibraryOwnershipStatus.wishlist
              : LibraryOwnershipStatus.notOwned),
    isRead: d.isRead,
    rating: d.rating,
    purchaseDate: d.purchaseDate != null
        ? DateTime.tryParse(d.purchaseDate!)
        : null,
    pricePaid: d.pricePaid,
    quantityOwned: d.quantityOwned,
    format: d.format == "digital"
        ? LibraryItemFormat.digital
        : (d.format == "both"
              ? LibraryItemFormat.both
              : LibraryItemFormat.print),
    firstReadAt: d.firstReadAt != null
        ? DateTime.tryParse(d.firstReadAt!)
        : null,
    conditionGrade: d.conditionGrade,
    acquiredOn: d.acquiredOn != null ? DateTime.tryParse(d.acquiredOn!) : null,
    notes: d.notes,
    createdAt: DateTime.tryParse(d.createdAt) ?? DateTime.now(),
    updatedAt: DateTime.tryParse(d.updatedAt) ?? DateTime.now(),
  );

  return toCollectionItem(
    domainItem,
    series?.id ?? (d.metronSeriesId > 0 ? d.metronSeriesId : null),
    series?.name,
    series?.volume,
    series?.yearBegan,
    issue?.number ?? "",
    issue?.imageUrl,
    issue?.coverDate != null ? DateTime.tryParse(issue!.coverDate!) : null,
    issue?.storeDate != null ? DateTime.tryParse(issue!.storeDate!) : null,
    issue?.modified != null ? DateTime.tryParse(issue!.modified!) : null,
  );
}

void schedulePriceBackfill(Ref ref, Map<int, double> priceBackfill) {
  if (priceBackfill.isEmpty) return;
  Future.microtask(() async {
    try {
      final repo = ref.read(libraryRepositoryProvider);
      await repo.batchUpdatePricePaid(priceBackfill);
      ref.invalidate(collectionStatsProvider);
    } catch (e) {
      AppLogger.warning("Failed to batch backfill cover prices", error: e);
    }
  });
}
