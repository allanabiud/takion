import "dart:math";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class SuggestionIssueTileData {
  const SuggestionIssueTileData({
    required this.issue,
    required this.collectionItemId,
    required this.isCollected,
    required this.isRead,
    this.rating,
  });

  final IssueList issue;
  final int collectionItemId;
  final bool isCollected;
  final bool isRead;
  final int? rating;
}

LibraryItem _randomLibraryItemByPredicate(
  List<LibraryItem> items,
  bool Function(LibraryItem item) predicate, {
  required String emptyError,
}) {
  final random = Random();

  if (items.isEmpty) {
    throw StateError("No collection items found.");
  }

  final matches = items.where(predicate).toList();
  if (matches.isNotEmpty) {
    return matches[random.nextInt(matches.length)];
  }

  throw StateError(emptyError);
}

/// The first unread comic of one series. [step] moves on to the next series.
LibraryItem _pickUnreadSuggestion(List<LibraryItem> items, int step) {
  final unread = items.where((item) {
    final isCollected = item.ownershipStatus == LibraryOwnershipStatus.owned;
    final isWishlisted =
        item.ownershipStatus == LibraryOwnershipStatus.wishlist;
    return isCollected && !item.isRead && !isWishlisted;
  }).toList();
  if (unread.isEmpty) {
    throw StateError(
      "No collected and unread issues found in your collection.",
    );
  }

  // First unread issue per series, by lowest metronIssueId.
  final earliestBySeries = <int, LibraryItem>{};
  for (final item in unread) {
    final existing = earliestBySeries[item.metronSeriesId];
    if (existing == null || item.metronIssueId < existing.metronIssueId) {
      earliestBySeries[item.metronSeriesId] = item;
    }
  }

  final candidates = earliestBySeries.values.toList();
  // Deterministic sort by seriesId and issueId to avoid jitter on background sync updates
  candidates.sort((a, b) {
    final bySeries = a.metronSeriesId.compareTo(b.metronSeriesId);
    if (bySeries != 0) return bySeries;
    return a.metronIssueId.compareTo(b.metronIssueId);
  });
  return candidates[step % candidates.length];
}

/// [item] with the names and cover that are stored, or null when its series is
/// not known yet. A sync brings the names, so Metron is not asked for them.
Future<SuggestionIssueTileData?> _toSuggestionTileData(
  Ref ref,
  LibraryItem item,
) async {
  final catalog = ref.read(localCatalogRepositoryProvider);
  final issue = await catalog.getIssue(item.metronIssueId);
  final series = await catalog.getSeries(
    issue?.seriesId ?? item.metronSeriesId,
  );
  final seriesName = series?.name.trim() ?? "";
  if (series == null || seriesName.isEmpty) return null;

  final number = issue?.number.trim() ?? "";
  return SuggestionIssueTileData(
    issue: IssueList(
      id: item.metronIssueId,
      name: number.isEmpty ? seriesName : "$seriesName #$number",
      number: number,
      series: Series(
        id: series.id,
        name: seriesName,
        volume: series.volume,
        yearBegan: series.yearBegan,
      ),
      coverDate: issue?.coverDate,
      storeDate: issue?.storeDate,
      image: issue?.imageUrl,
      modified: issue?.modified,
    ),
    collectionItemId: item.id.hashCode,
    isCollected:
        item.ownershipStatus == LibraryOwnershipStatus.owned &&
        item.quantityOwned > 0,
    isRead: item.isRead,
    rating: item.rating,
  );
}

/// How often the user asked for another comic to read.
class ReadNextStep extends Notifier<int> {
  @override
  int build() => 0;

  void showAnother() => state++;
}

final readNextStepProvider = NotifierProvider<ReadNextStep, int>(
  ReadNextStep.new,
);

final readingSuggestionProvider = FutureProvider<LibraryItem?>((ref) async {
  final step = ref.watch(readNextStepProvider);
  final items = await ref.watch(allLibraryItemsProvider.future);
  try {
    return _pickUnreadSuggestion(items, step);
  } on StateError {
    return null;
  }
});

final readingSuggestionIssueProvider = FutureProvider<SuggestionIssueTileData?>(
  (ref) async {
    final item = await ref.watch(readingSuggestionProvider.future);
    if (item == null) return null;
    return _toSuggestionTileData(ref, item);
  },
);

final rateSuggestionProvider = FutureProvider<LibraryItem?>((ref) async {
  final items = await ref.watch(allLibraryItemsProvider.future);
  try {
    return _randomLibraryItemByPredicate(items, (item) {
      final rating = item.rating;
      return item.isRead && (rating == null || rating <= 0);
    }, emptyError: "No read and unrated issues found in your collection.");
  } on StateError {
    return null;
  }
});

final rateSuggestionIssueProvider = FutureProvider<SuggestionIssueTileData?>((
  ref,
) async {
  final item = await ref.watch(rateSuggestionProvider.future);
  if (item == null) return null;
  return _toSuggestionTileData(ref, item);
});
