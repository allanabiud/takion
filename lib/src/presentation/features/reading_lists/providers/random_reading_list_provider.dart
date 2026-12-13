import "dart:math";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";

final _seedProvider = Provider<int>((ref) => Random().nextInt(1 << 30));

/// A list that is not finished. It stays the same while the app is open,
/// unless it gets finished.
final randomReadingListProvider = Provider.autoDispose<LocalReadingList?>((
  ref,
) {
  final lists = ref.watch(localReadingListsProvider).value ?? const [];
  final seed = ref.watch(_seedProvider);
  final order = [...lists]
    ..sort((a, b) => (a.id.hashCode ^ seed).compareTo(b.id.hashCode ^ seed));
  for (final list in order) {
    final progress = ref.watch(readingListProgressProvider(list));
    if (progress.readCount < progress.totalCount) return list;
  }
  return null;
});
