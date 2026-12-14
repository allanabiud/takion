import "dart:async";

import "package:drift/drift.dart"
    show ResultSetImplementation, TableUpdateQuery;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/stats_debounce.dart";
import "package:takion/src/presentation/providers/providers.dart";

final readingPeriodStatsProvider = StreamProvider.autoDispose
    .family<ReadingPeriodStats, LibraryFilter>((ref, filter) {
      final engine = ref.watch(periodStatsEngineProvider);
      return _reload(ref, engine.readingTables, () {
        final now = DateTime.now();
        return engine.loadReadingStats(filter.periodAt(now), now: now);
      });
    });

final collectionPeriodStatsProvider = StreamProvider.autoDispose
    .family<CollectionPeriodStats, LibraryFilter>((ref, filter) {
      final engine = ref.watch(periodStatsEngineProvider);
      return _reload(
        ref,
        engine.collectionTables,
        () => engine.loadCollectionStats(filter.periodAt(DateTime.now())),
      );
    });

/// Number of comics read on each local day.
final dailyReadActivityProvider =
    StreamProvider.autoDispose<Map<DateTime, int>>((ref) {
      final engine = ref.watch(periodStatsEngineProvider);
      return _reload(ref, engine.readingTables, engine.loadReadsPerDay);
    });

/// Runs [load] now and once things settle after [tables] change. Watching the
/// queries themselves would run them all for every write during a sync.
Stream<T> _reload<T>(
  Ref ref,
  Set<ResultSetImplementation> tables,
  Future<T> Function() load,
) {
  final controller = StreamController<T>();
  final debounced = DebouncedWorker();
  var generation = 0;

  Future<void> run() async {
    final current = ++generation;
    try {
      final result = await load();
      if (current == generation && !controller.isClosed) controller.add(result);
    } catch (error, stackTrace) {
      if (current == generation && !controller.isClosed) {
        controller.addError(error, stackTrace);
      }
    }
  }

  final updates = ref
      .watch(driftDatabaseProvider)
      .tableUpdates(TableUpdateQuery.onAllTables(tables))
      .listen((_) => debounced.schedule(run));
  unawaited(run());

  ref.onDispose(() {
    updates.cancel();
    debounced.cancel();
    controller.close();
  });
  return controller.stream;
}
