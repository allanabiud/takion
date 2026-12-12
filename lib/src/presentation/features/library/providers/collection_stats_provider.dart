import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/stats_debounce.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

/// Metron's own totals, or null when signed out or offline. Kept for a while
/// so that moving between library pages does not request them each time.
final remoteCollectionStatsProvider =
    FutureProvider.autoDispose<CollectionStats?>((ref) async {
      ref.keepAliveFor(const Duration(minutes: 15));
      final isConnected = ref.watch(metronConnectionProvider).value ?? false;
      if (!isConnected) return null;
      try {
        return await ref
            .watch(metronCollectionRepositoryProvider)
            .getCollectionStats();
      } catch (_) {
        return null;
      }
    });

/// Metron's totals where available, and local ones otherwise.
final collectionStatsProvider = StreamProvider.autoDispose<CollectionStats>((
  ref,
) {
  final controller = StreamController<CollectionStats>();
  final debounced = DebouncedWorker();
  CollectionStats? local;
  CollectionStats? remote;

  void emit() {
    if (local == null || controller.isClosed) return;
    controller.add(_merge(local!, remote));
  }

  final subscription = ref
      .watch(collectionAnalyticsEngineProvider)
      .watchCollectionStats()
      .listen((stats) {
        final isFirst = local == null;
        local = stats;
        isFirst ? emit() : debounced.schedule(emit);
      }, onError: controller.addError);

  ref.listen(remoteCollectionStatsProvider, (_, next) {
    if (!next.hasValue) return;
    remote = next.value;
    emit();
  }, fireImmediately: true);

  ref.onDispose(() {
    subscription.cancel();
    debounced.cancel();
    controller.close();
  });

  return controller.stream;
});

CollectionStats _merge(CollectionStats local, CollectionStats? remote) {
  if (remote == null) return local;
  int pick(int remoteCount, int localCount) =>
      remoteCount > 0 ? remoteCount : localCount;

  final remoteValue = remote.totalValue.replaceFirst(r"$", "");
  return CollectionStats(
    totalItems: pick(remote.totalItems, local.totalItems),
    totalQuantity: pick(remote.totalQuantity, local.totalQuantity),
    totalValue: remoteValue.isEmpty || remoteValue == "0.00"
        ? local.totalValue
        : "\$$remoteValue",
    readCount: pick(remote.readCount, local.readCount),
    unreadCount: pick(remote.unreadCount, local.unreadCount),
    ratingCount: pick(remote.ratingCount, local.ratingCount),
    averageRating: remote.averageRating ?? local.averageRating,
    coverYearOldest: remote.coverYearOldest ?? local.coverYearOldest,
    coverYearNewest: remote.coverYearNewest ?? local.coverYearNewest,
    unratedCount: local.unratedCount,
    wishlistCount: local.wishlistCount,
    byFormat: remote.byFormat.isNotEmpty ? remote.byFormat : local.byFormat,
  );
}
