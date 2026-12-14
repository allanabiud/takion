import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/domain/reading_list/services/metron_list_import.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:uuid/uuid.dart";

/// The reading lists in the library, as they are stored.
final localReadingListsProvider =
    StreamNotifierProvider<LocalReadingListsNotifier, List<LocalReadingList>>(
      LocalReadingListsNotifier.new,
    );

/// The methods throw when nothing was saved, so that the page can say so.
class LocalReadingListsNotifier extends StreamNotifier<List<LocalReadingList>> {
  static const _refreshAfter = Duration(days: 7);

  LocalReadingListRepository get _repository =>
      ref.read(localReadingListRepositoryProvider);

  @override
  Stream<List<LocalReadingList>> build() =>
      ref.watch(localReadingListRepositoryProvider).watchAllLists();

  Future<void> addList(LocalReadingList list) => _repository.createList(list);

  Future<void> updateList(LocalReadingList list) =>
      _repository.updateList(list);

  Future<void> deleteList(String id) => _repository.deleteList(id);

  Future<void> followMetronList(MetronReadingListDetailData data) async {
    final existing = await _repository.findByMetronSourceId(data.detail.id);
    await addList(
      readingListFromMetron(data.detail, data.items, existing: existing),
    );
  }

  Future<void> followArc(int arcId) async {
    final existing = await _repository.findByMetronArcId(arcId);
    await addList(await _fetchArc(arcId, existing: existing));
  }

  /// Saves [list] again as one that can be edited.
  Future<LocalReadingList> copyList(LocalReadingList list) async {
    final now = DateTime.now();
    final copy = LocalReadingList(
      id: const Uuid().v4(),
      title: "${list.title} (copy)",
      description: list.description,
      isOrdered: list.isOrdered,
      contentType: list.contentType,
      createdAt: now,
      updatedAt: now,
      items: list.items,
    );
    await addList(copy);
    return copy;
  }

  /// Brings a list that follows one on Metron, or a story arc, up to date.
  /// Returns whether anything changed.
  Future<bool> refreshFollowed(LocalReadingList list) async {
    final LocalReadingList latest;
    if (list.metronSourceId case final id?) {
      final repository = ref.read(catalogRepositoryProvider);
      latest = readingListFromMetron(
        await repository.getReadingListDetail(id, forceRefresh: true),
        await repository.getReadingListItems(id),
        existing: list,
      );
    } else if (list.metronArcId case final id?) {
      latest = await _fetchArc(id, existing: list, forceRefresh: true);
    } else {
      return false;
    }
    // An answer without any comics is more likely a hiccup than an empty list.
    if (latest.items.isEmpty && list.items.isNotEmpty) return false;
    final isSame =
        latest.copyWith(
          updatedAt: list.updatedAt,
          lastSyncedAt: list.lastSyncedAt,
        ) ==
        list;
    if (isSame) {
      await _repository.markSynced(list.id, latest.lastSyncedAt!);
    } else {
      await updateList(latest);
    }
    return !isSame;
  }

  /// Looks for new comics in a followed list that was not checked lately.
  Future<void> refreshIfStale(LocalReadingList list) async {
    if (!list.isMetronImported) return;
    final checkedAt = list.lastSyncedAt;
    if (checkedAt != null &&
        DateTime.now().difference(checkedAt) < _refreshAfter) {
      return;
    }
    try {
      await refreshFollowed(list);
    } catch (e) {
      AppLogger.debug("Could not refresh a followed reading list", error: e);
    }
  }

  Future<LocalReadingList> _fetchArc(
    int arcId, {
    LocalReadingList? existing,
    bool forceRefresh = false,
  }) async {
    final repository = ref.read(catalogRepositoryProvider);
    return readingListFromArc(
      await repository.getArcDetails(arcId, forceRefresh: forceRefresh),
      await repository.getArcIssueListAll(arcId, forceRefresh: forceRefresh),
      existing: existing,
    );
  }
}
