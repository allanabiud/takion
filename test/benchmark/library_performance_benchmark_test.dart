import "package:drift/drift.dart";
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/collection/analytics/collection_analytics_engine.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

const _items = 5000;
const _issues = 20000;
const _series = 400;

Future<void> seed(AppDatabase db) => db.batch((batch) {
  batch.insertAll(db.metronSeries, [
    for (var i = 1; i <= _series; i++)
      MetronSeriesCompanion.insert(
        id: Value(i),
        name: "Series $i",
        issueCount: const Value(50),
      ),
  ]);
  batch.insertAll(db.metronIssues, [
    for (var i = 1; i <= _issues; i++)
      MetronIssuesCompanion.insert(
        id: Value(i),
        number: "${i ~/ _series}",
        seriesId: Value(i % _series + 1),
        imageUrl: Value("https://example.com/$i.jpg"),
        coverDate: Value("${1990 + i % 35}-01-01T00:00:00.000"),
        price: const Value("3.99"),
        description: Value("A long synopsis. " * 40),
      ),
  ]);
  batch.insertAll(db.libraryItems, [
    for (var i = 1; i <= _items; i++)
      LibraryItemsCompanion.insert(
        id: "lib-$i",
        userId: "local-user",
        metronIssueId: i,
        metronSeriesId: i % _series + 1,
        ownershipStatus: "owned",
        isRead: i.isEven,
        format: "print",
        createdAt: "2026-01-01T00:00:00.000Z",
        updatedAt: "2026-01-01T00:00:00.000Z",
      ),
  ]);
});

/// Ceilings are generous, so that only a return to loading whole tables into
/// memory fails here and not a slow machine.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await seed(db);
    container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<T> timed<T>(
    String label,
    int maxMilliseconds,
    Future<T> Function() body,
  ) async {
    await body();
    final watch = Stopwatch();
    late T result;
    for (var i = 0; i < 5; i++) {
      // Drift replays recent results of a watched query until its tables
      // change, which would hide the cost of running it.
      db.markTablesUpdated(db.allTables);
      await pumpEventQueue();
      watch.start();
      result = await body();
      watch.stop();
    }
    final average = watch.elapsedMilliseconds / 5;
    printOnFailure("$label: $average ms");
    if (const bool.fromEnvironment("PRINT_TIMINGS")) {
      // ignore: avoid_print
      print("BENCH $label: $average ms");
    }
    expect(average, lessThan(maxMilliseconds), reason: label);
    return result;
  }

  test("collection totals", () async {
    final stats = await timed(
      "collection totals",
      150,
      () => CollectionAnalyticsEngine(db).watchCollectionStats().first,
    );
    expect(stats.totalItems, _items);
    expect(stats.totalValue, r"$19,950.00");
  });

  test("library items of one series", () async {
    final items = await timed("one series", 50, () async {
      final provider = seriesCollectionItemsProvider(5);
      final subscription = container.listen(provider, (_, _) {});
      final result = await container.read(provider.future);
      subscription.close();
      container.invalidate(provider);
      return result;
    });
    expect(items, hasLength(13));
  });

  test("series list with covers worked out from issues", () async {
    final series = await timed(
      "series list",
      150,
      () => db.libraryItemDao.getSeriesSummariesByCategory(
        ownershipStatus: "owned",
      ),
    );
    expect(series, hasLength(_series));
    expect(series.every((row) => row.computedCoverUrl != null), isTrue);
  });
}
