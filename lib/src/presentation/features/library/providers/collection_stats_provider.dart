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

/// The totals of the library.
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

/// The numbers are the same as on the pages they open, so they come from the
/// device once anything is stored there. Metron also counts comics that were
/// only read as part of the collection, and its totals are some minutes old.
/// Only its value is better, as the device does not know every price.
CollectionStats _merge(CollectionStats local, CollectionStats? remote) {
  if (remote == null) return local;
  final isStored = local.totalItems > 0 || local.readCount > 0;
  final counts = isStored ? local : remote;
  final remoteValue = remote.totalValue.replaceFirst(r"$", "");
  return CollectionStats(
    totalItems: counts.totalItems,
    totalQuantity: counts.totalQuantity,
    totalValue: remoteValue.isEmpty || remoteValue == "0.00"
        ? local.totalValue
        : "\$$remoteValue",
    readCount: counts.readCount,
    unreadCount: counts.unreadCount,
    ratingCount: counts.ratingCount,
    averageRating: counts.averageRating,
    coverYearOldest: counts.coverYearOldest,
    coverYearNewest: counts.coverYearNewest,
    unratedCount: local.unratedCount,
    wishlistCount: local.wishlistCount,
    byFormat: counts.byFormat,
  );
}
