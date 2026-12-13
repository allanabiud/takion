import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// How many issues of each series are owned and read, for lists of series.
final seriesProgressProvider =
    StreamProvider.autoDispose<Map<int, ({int owned, int read})>>(
      (ref) =>
          ref.watch(driftDatabaseProvider).libraryItemDao.watchSeriesProgress(),
    );
