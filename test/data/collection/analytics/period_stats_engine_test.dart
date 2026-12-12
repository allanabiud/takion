import "package:drift/drift.dart" hide isNotNull, isNull;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/collection/analytics/period_stats_engine.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";

void main() {
  late AppDatabase db;
  late PeriodStatsEngine engine;

  // A Wednesday.
  final now = DateTime(2026, 9, 23, 12);

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    engine = PeriodStatsEngine(db);
  });

  tearDown(() => db.close());

  Future<void> addItem(
    int issueId, {
    int seriesId = 10,
    bool isRead = false,
    String ownership = "owned",
    String? firstReadAt,
    String? acquiredOn,
    double? pricePaid,
    int? rating,
    int quantity = 1,
  }) => db.libraryItemDao.upsert(
    LibraryItemsCompanion.insert(
      id: "lib-$issueId",
      userId: "local-user",
      metronIssueId: issueId,
      metronSeriesId: seriesId,
      ownershipStatus: ownership,
      isRead: isRead,
      format: "print",
      rating: Value(rating),
      firstReadAt: Value(firstReadAt),
      acquiredOn: Value(acquiredOn),
      pricePaid: Value(pricePaid),
      quantityOwned: Value(quantity),
      createdAt: "2026-01-01T00:00:00.000Z",
      updatedAt: "2026-01-01T00:00:00.000Z",
    ),
  );

  var logId = 0;
  Future<void> addLog(int issueId, String readAt) => db.readLogDao.insert(
    LibraryReadLogsCompanion.insert(
      id: "log-${logId++}",
      userId: "local-user",
      collectionItemId: "lib-$issueId",
      readAt: readAt,
      createdAt: readAt,
    ),
  );

  Future<void> addIssue(int id, {int? seriesId, int? publisherId}) => db
      .into(db.metronIssues)
      .insert(
        MetronIssuesCompanion.insert(
          id: Value(id),
          number: "$id",
          seriesId: Value(seriesId),
          publisherId: Value(publisherId),
          price: const Value("3.99"),
        ),
      );

  Future<ReadingPeriodStats> reading(LibraryFilter filter) =>
      engine.loadReadingStats(filter.periodAt(now), now: now);

  Future<CollectionPeriodStats> collection(LibraryFilter filter) =>
      engine.loadCollectionStats(filter.periodAt(now));

  test("an empty library has empty stats", () async {
    for (final filter in LibraryFilter.values) {
      final read = await reading(filter);
      expect(read.reads, 0);
      expect(read.averageRating, isNull);
      expect(read.currentStreak, 0);
      expect((await collection(filter)).added, 0);
    }
  });

  test("reading stats follow the period", () async {
    await addItem(1, isRead: true, rating: 5);
    await addItem(2, isRead: true, rating: 3, seriesId: 11);
    await addItem(3, isRead: true, rating: 1);
    await addItem(4, isRead: true, firstReadAt: "2025-05-01T12:00:00");
    // Known to be read, but not when.
    await addItem(5, isRead: true);
    // Not read any more.
    await addItem(6, firstReadAt: "2026-09-22T12:00:00");
    await addLog(1, "2026-09-21T12:00:00");
    await addLog(2, "2026-09-22T12:00:00");
    await addLog(3, "2026-09-03T12:00:00");
    // A re-read, also recorded a second time by another device.
    await addLog(3, "2026-09-22T09:00:00");
    await addLog(3, "2026-09-22T09:00:01");
    // Last week and last month.
    await addLog(2, "2026-09-15T12:00:00");
    await addLog(2, "2026-08-10T12:00:00");

    final week = await reading(LibraryFilter.week);
    expect(week.reads, 3);
    expect(week.previousReads, 1);
    expect(week.activeDays, 2);
    expect(week.bestStreak, 2);
    expect(week.seriesRead, 2);
    expect(week.rereads, 2);
    expect(week.ratings, {5: 1, 3: 1, 1: 1});
    expect(week.averageRating, 3);
    expect(week.recent.map((read) => read.issueId), [2, 3, 1]);

    final month = await reading(LibraryFilter.month);
    expect(month.reads, 5);
    expect(month.previousReads, 1);
    expect(month.activeDays, 4);

    final year = await reading(LibraryFilter.year);
    expect(year.reads, 6);
    expect(year.previousReads, 1);

    final allTime = await reading(LibraryFilter.allTime);
    expect(allTime.reads, 8);
    expect(allTime.previousReads, isNull);
    expect(allTime.activeDays, 6);
    expect(allTime.rereads, 3);
  });

  test("a read counts on the day it was where you are", () async {
    await addItem(1, isRead: true);
    await addItem(2, isRead: true);
    await addItem(3, isRead: true);
    final lateEvening = DateTime(2026, 9, 22, 23, 59);
    final earlyMorning = DateTime(2026, 9, 22, 0, 1);
    await addLog(1, lateEvening.toUtc().toIso8601String());
    await addLog(2, earlyMorning.toUtc().toIso8601String());
    await addLog(3, lateEvening.toIso8601String());

    expect(await engine.loadReadsPerDay(), {DateTime(2026, 9, 22): 3});
  });

  test("a month is compared with the same days of the last one", () async {
    await addItem(1, isRead: true);
    await addItem(2, isRead: true);
    await addLog(1, "2026-08-23T12:00:00");
    await addLog(2, "2026-08-24T12:00:00");
    expect((await reading(LibraryFilter.month)).previousReads, 1);

    // January has more days than February.
    final january31 = StatsPeriod.month(DateTime(2026, 3, 31));
    expect(january31.previousTo, DateTime(2026, 3));
  });

  test("streaks last until the end of the next day", () async {
    for (final (index, day) in [1, 2, 3, 4, 20, 21, 22].indexed) {
      await addItem(
        index + 1,
        isRead: true,
        firstReadAt: "2026-09-${"$day".padLeft(2, "0")}T12:00:00",
      );
    }
    final stats = await reading(LibraryFilter.week);
    expect(stats.currentStreak, 3);
    expect(stats.longestStreak, 4);
    expect(stats.bestStreak, 2);

    final later = await engine.loadReadingStats(
      LibraryFilter.week.periodAt(DateTime(2026, 9, 24)),
      now: DateTime(2026, 9, 24),
    );
    expect(later.currentStreak, 0);
  });

  test("collection stats follow the period", () async {
    for (var id = 1; id <= 4; id++) {
      await addIssue(id, seriesId: id == 1 ? 10 : 11);
    }
    await addItem(1, acquiredOn: "2026-09-22T12:00:00", pricePaid: 10);
    await addItem(
      2,
      seriesId: 11,
      acquiredOn: "2026-09-02T12:00:00",
      quantity: 2,
    );
    await addItem(3, seriesId: 11, acquiredOn: "2026-08-02T12:00:00");
    await addItem(4, ownership: "not_owned", acquiredOn: "2026-09-22T12:00:00");
    await db.pullListDao.batchUpsert([
      for (final (id, day) in [(1, 23), (2, 25), (3, 30)])
        PullListEntriesCompanion.insert(
          id: "pull-$id",
          userId: "local-user",
          metronIssueId: id,
          metronSeriesId: 10,
          entryStatus: "upcoming",
          releaseDate: Value(DateTime(2026, 9, day)),
          source: "manual",
          generatedAt: "",
          createdAt: "",
          updatedAt: "",
        ),
    ]);

    final week = await collection(LibraryFilter.week);
    expect(week.added, 1);
    expect(week.value, 10);
    expect(week.newSeries, 1);
    expect(week.pulls, 2);

    final month = await collection(LibraryFilter.month);
    expect(month.added, 2);
    expect(month.value, closeTo(10 + 2 * 3.99, 0.001));
    expect(month.previousAdded, 1);
    // Series 11 was started in August.
    expect(month.newSeries, 1);
    expect(month.pulls, 3);

    expect((await collection(LibraryFilter.allTime)).added, 3);
  });

  test("rankings count distinct comics in the period", () async {
    await db.batch((batch) {
      batch.insertAll(db.metronPublishers, [
        MetronPublishersCompanion.insert(id: const Value(1), name: "DC"),
        MetronPublishersCompanion.insert(id: const Value(2), name: "Marvel"),
      ]);
      batch.insertAll(db.metronSeries, [
        MetronSeriesCompanion.insert(
          id: const Value(10),
          name: "Batman",
          publisherId: const Value(1),
        ),
        MetronSeriesCompanion.insert(
          id: const Value(11),
          name: "Thor",
          publisherId: const Value(2),
        ),
      ]);
      batch.insert(
        db.metronCharacters,
        MetronCharactersCompanion.insert(id: const Value(1), name: "Robin"),
      );
      batch.insert(
        db.metronCreators,
        MetronCreatorsCompanion.insert(id: const Value(1), name: "Jim Lee"),
      );
      for (final id in [1, 2, 3]) {
        batch.insert(
          db.issueCharacters,
          IssueCharactersCompanion.insert(issueId: id, characterId: 1),
        );
      }
      batch.insert(
        db.issueCreators,
        IssueCreatorsCompanion.insert(issueId: 1, creatorId: 1),
      );
    });
    await addIssue(1, seriesId: 10);
    await addIssue(2, seriesId: 10);
    // Published by Marvel, although its series is not.
    await addIssue(3, seriesId: 10, publisherId: 2);
    await addIssue(4, seriesId: 11);
    for (final (id, series) in [(1, 10), (2, 10), (3, 10), (4, 11)]) {
      await addItem(
        id,
        seriesId: series,
        isRead: true,
        acquiredOn: "2026-09-22T12:00:00",
      );
      await addLog(id, "2026-09-22T12:00:00");
    }
    await addLog(1, "2026-09-21T12:00:00");
    await addLog(4, "2026-08-21T12:00:00");

    for (final rankings in [
      (await reading(LibraryFilter.week)).rankings,
      (await collection(LibraryFilter.week)).rankings,
    ]) {
      expect(rankings.series.map((e) => (e.name, e.count)), [
        ("Batman", 3),
        ("Thor", 1),
      ]);
      expect(rankings.publishers.map((e) => (e.name, e.count)), [
        ("DC", 2),
        ("Marvel", 2),
      ]);
      expect(rankings.characters.single.count, 3);
      expect(rankings.creators.single.count, 1);
    }
  });
}
