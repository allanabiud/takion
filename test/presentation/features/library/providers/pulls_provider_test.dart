import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/entities.dart"
    show IssueList, PullListEntryStatus, Series;
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";

const _seriesId = 7;

Future<void> _addEntry(
  AppDatabase db,
  int issueId,
  PullListEntryStatus status,
) {
  final now = DateTime.now().toUtc().toIso8601String();
  return db.pullListDao.upsert(
    PullListEntriesCompanion(
      id: Value("pull-$issueId"),
      userId: const Value("local-user"),
      metronIssueId: Value(issueId),
      metronSeriesId: const Value(_seriesId),
      entryStatus: Value(status.name),
      releaseDate: Value(dateOnly(DateTime.now())),
      source: const Value("manual"),
      generatedAt: Value(now),
      createdAt: Value(now),
      updatedAt: Value(now),
    ),
  );
}

Future<void> _subscribe(AppDatabase db) {
  final now = DateTime.now().toUtc().toIso8601String();
  return db
      .into(db.seriesSubscriptions)
      .insert(
        SeriesSubscriptionsCompanion.insert(
          id: "sub-$_seriesId",
          userId: "local-user",
          metronSeriesId: _seriesId,
          isActive: true,
          subscribedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
}

class _FakeWeeklyReleases extends WeeklyReleases {
  _FakeWeeklyReleases(this.issues);

  final List<IssueList> issues;

  @override
  Future<List<IssueList>> build([DateTime? date]) async => issues;
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        weeklyReleasesProvider.overrideWith2(
          (_) => _FakeWeeklyReleases([
            IssueList(
              id: 1,
              name: "Storm",
              number: "1",
              series: const Series(
                id: _seriesId,
                name: "Storm",
                volume: 1,
                yearBegan: 2024,
              ),
              storeDate: dateOnly(DateTime.now()),
              coverDate: null,
              image: null,
              modified: null,
            ),
          ]),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<bool> isPulled(int issueId, DateTime releaseDate) async {
    final provider = issueIsPulledProvider((
      issueId: issueId,
      seriesId: _seriesId,
      releaseDate: releaseDate,
    ));
    final sub = container.listen(provider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final value = sub.read();
    sub.close();
    return value;
  }

  test("only coming issues of a subscribed series count as pulled", () async {
    await _subscribe(db);
    await _addEntry(db, 2, PullListEntryStatus.skipped);
    final today = DateTime.now();

    expect(await isPulled(1, today), isTrue);
    expect(await isPulled(2, today), isFalse, reason: "skipped");
    expect(
      await isPulled(3, today.subtract(const Duration(days: 60))),
      isFalse,
      reason: "back issue",
    );
  });

  test("an issue on the pull list counts without a subscription", () async {
    await _addEntry(db, 1, PullListEntryStatus.upcoming);

    expect(await isPulled(1, DateTime.now()), isTrue);
    expect(await isPulled(2, DateTime.now()), isFalse);
  });

  test("this week's pulls follow changes to the pull list", () async {
    final counts = <int>[];
    container.listen(currentWeekPullsProvider, (_, next) {
      if (next.hasValue && !next.isLoading) counts.add(next.value!.length);
    });
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 80));

    await settle();
    await _addEntry(db, 1, PullListEntryStatus.upcoming);
    await settle();
    await _addEntry(db, 1, PullListEntryStatus.skipped);
    await settle();

    expect(counts, [0, 1, 0]);
  });
}
