import "package:takion/src/domain/entities.dart";

abstract class LocalReadingListRepository {
  Future<void> createList(LocalReadingList list);
  Future<void> updateList(LocalReadingList list);

  /// Notes that the list was compared with Metron without any changes.
  Future<void> markSynced(String listId, DateTime time);
  Future<void> deleteList(String id);
  Stream<List<LocalReadingList>> watchAllLists();
  Future<List<LocalReadingList>> getAllLists();
  Future<LocalReadingList?> getListById(String id);

  /// Adds those of [items] that are not in the list yet, and returns how many
  /// that were.
  Future<int> addItemsToList(String listId, List<LocalReadingListItem> items);
  Future<LocalReadingList?> findByMetronSourceId(int metronSourceId);
  Future<LocalReadingList?> findByMetronArcId(int metronArcId);
}
