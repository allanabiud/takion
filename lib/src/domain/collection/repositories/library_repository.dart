import "dart:async";

import "package:takion/src/domain/entities.dart";

abstract class LibraryRepository {
  Stream<List<LibraryItem>> watchItems();

  Stream<List<LibraryItem>> watchItemsByOwnershipStatus(
    LibraryOwnershipStatus status,
  );

  Stream<List<LibraryItem>> watchItemsByIsRead(bool isRead);

  Future<int> getItemCount();

  Future<int> getItemCountByOwnershipStatus(LibraryOwnershipStatus status);

  Future<List<LibraryItem>> listItems({int limit = 50, int offset = 0});

  Future<List<LibraryItem>> listItemsByOwnershipStatus(
    LibraryOwnershipStatus status, {
    int limit = 50,
    int offset = 0,
  });

  Future<LibraryItem?> getItemByIssueId(int metronIssueId);

  Future<List<LibraryItem>> getItemsBySeriesId(int metronSeriesId);

  Future<void> batchDeleteReadLogsByItemIds(List<String> collectionItemIds);

  Future<LibraryItem> upsertItem({
    required int metronIssueId,
    required int metronSeriesId,
    required LibraryOwnershipStatus ownershipStatus,
    bool isRead = false,
    int? rating,
    DateTime? purchaseDate,
    double? pricePaid,
    int quantityOwned = 1,
    LibraryItemFormat format = LibraryItemFormat.print,
    DateTime? firstReadAt,
    String? conditionGrade,
    DateTime? acquiredOn,
    String? notes,
  });

  Future<List<LibraryReadLog>> getReadLogsByIssueId(int metronIssueId);

  Future<LibraryReadLog> addReadLog({
    required int metronIssueId,
    required DateTime readAt,
    int? rating,
    String? notes,
    bool isAnother = false,
  });

  /// Queues a read on an unknown date, for an item stored as read.
  Future<void> addUndatedRead({required int metronIssueId, int? rating});

  /// Moves a read to the date [to], or to an unknown date if that is null.
  /// Returns whether Metron was already sent the old date, which it keeps.
  Future<bool> changeReadDate({
    required int metronIssueId,
    required String? readLogId,
    required DateTime? to,
  });

  Future<void> deleteReadLogById(String readLogId);

  Future<void> deleteItemByIssueId(int metronIssueId);

  Future<Set<int>> getOwnedIssueIds(List<int> metronIssueIds);

  Future<void> updateItemPricePaid(int metronIssueId, double pricePaid);

  Future<void> batchUpdatePricePaid(Map<int, double> priceByIssueId);
}
