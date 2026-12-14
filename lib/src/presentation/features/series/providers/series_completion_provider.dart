import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// How many issues of each series are owned, read and left to read.
final seriesProgressProvider =
    StreamProvider.autoDispose<Map<int, ({int owned, int read, int unread})>>(
      (ref) =>
          ref.watch(driftDatabaseProvider).libraryItemDao.watchSeriesProgress(),
    );
