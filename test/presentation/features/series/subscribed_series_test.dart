import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart" hide SeriesSubscription;
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  test("series that have ended are told from those still coming out", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final now = DateTime.now();
    String day(int offset) => DateTime(
      now.year,
      now.month,
      now.day + offset,
    ).toIso8601String().substring(0, 10);
    Future<void> add(
      int id, {
      String? status,
      int? yearEnd,
      int? lastDay,
    }) async {
      await db
          .into(db.metronSeries)
          .insert(
            MetronSeriesCompanion.insert(
              id: Value(id),
              name: "Series $id",
              status: Value(status),
              yearEnd: Value(yearEnd),
            ),
          );
      if (lastDay != null) {
        await db
            .into(db.metronIssues)
            .insert(
              MetronIssuesCompanion.insert(
                id: Value(id * 10),
                number: "1",
                seriesId: Value(id),
                storeDate: Value(day(lastDay)),
              ),
            );
      }
      await PullListCommandService(db).subscribe(seriesId: id);
    }

    await add(1, status: "Ongoing", lastDay: -5);
    await add(2, status: "Completed", yearEnd: 2020, lastDay: -500);
    await add(3, status: "Cancelled");
    // Finished, but its last comic is still to come.
    await add(4, status: "Completed", yearEnd: 2026, lastDay: 0);
    await add(5, status: "Hiatus", lastDay: -400);
    // Only brief mentions of these two are stored.
    await add(6, yearEnd: 2019, lastDay: -900);
    await add(7);
    // Not even that.
    await PullListCommandService(db).subscribe(seriesId: 8);

    container.listen(subscribedSeriesProvider, (_, _) {});
    final all = await container.read(subscribedSeriesProvider.future);
    expect(all, hasLength(8));
    Set<int> ids(bool Function(SubscribedSeries) test) =>
        all.where(test).map((item) => item.series.id).toSet();

    expect(ids((item) => item.isEnded), {2, 3, 6});
    expect(ids((item) => item.isQuiet), {5, 6, 7, 8});
    final finishing = all.firstWhere((item) => item.series.id == 4);
    expect(finishing.nextIssue?.id, 40);
    expect(finishing.latestIssue, isNull);
    final ongoing = all.firstWhere((item) => item.series.id == 1);
    expect(ongoing.nextIssue, isNull);
    expect(ongoing.latestIssue?.number, "1");
    expect(
      all.firstWhere((item) => item.series.id == 8).series.name,
      "Series 8",
    );
  });

  test("by next release, the soonest is first and ended series are last", () {
    final today = DateTime(2026, 12, 13);
    SubscribedSeries item(
      int id,
      String name, {
      int? days,
      bool ended = false,
    }) => SubscribedSeries(
      series: SeriesList(id: id, name: name, volume: 1, yearBegan: 2020),
      isEnded: ended,
      isQuiet: false,
      nextIssue: days == null
          ? null
          : (id: id * 10, number: "1", date: today.add(Duration(days: days))),
    );
    final items = [
      item(1, "Avengers", ended: true),
      item(2, "Batman"),
      item(3, "Wolverine", days: 3),
      item(4, "Daredevil", days: 3),
      item(5, "Saga", days: 0),
      item(6, "Aquaman", days: 40),
    ];
    List<int> sorted(ContentSortOption option) => [
      for (final item in sortSubscriptions(items, option)) item.series.id,
    ];

    expect(
      SortPreferenceContext.subscriptions.defaultOption,
      ContentSortOption.nextRelease,
    );
    expect(sorted(ContentSortOption.nextRelease), [5, 4, 3, 6, 2, 1]);
    expect(sorted(ContentSortOption.nameAsc), [6, 1, 2, 4, 5, 3]);
    expect(
      SortPreferenceContext.libraryRead.options,
      isNot(contains(ContentSortOption.nextRelease)),
    );
  });
}
