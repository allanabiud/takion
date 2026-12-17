import "package:dio/dio.dart";
import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/catalog/datasources/local/metron_page_cache_keys.dart";
import "package:takion/src/data/catalog/datasources/local/metron_local_data_source.dart";
import "package:takion/src/data/catalog/datasources/local/series_name_index.dart"
    as series_index;
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/catalog/repositories/metron_repository_impl.dart";
import "package:takion/src/data/common/drift/daos/junction_dao.dart";
import "package:takion/src/data/common/drift/daos/metron_entity_dao.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/common/publisher_groups.dart";

/// Answers the releases of a publisher with the series in [releases].
class _FakeMetron implements MetronRemoteDataSource {
  _FakeMetron(this.releases);

  final Map<String, List<int>> releases;
  final asked = <String>[];
  bool offline = false;

  @override
  Future<PagedResponseDto<IssueListDto>> getPublisherReleases(
    DateTime date, {
    required String publisherName,
    bool foc = false,
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    asked.add("${foc ? "foc" : "store"} $publisherName p$page");
    if (offline) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: "offline",
      );
    }
    final series = releases[publisherName] ?? const [];
    return PagedResponseDto(
      count: series.length,
      next: null,
      results: [
        for (final id in series)
          IssueListDto(
            id: id * 10,
            number: "1",
            image: null,
            series: IssueListSeriesDto(
              id: id,
              name: "Series $id",
              volume: 1,
              yearBegan: 2025,
            ),
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError("${invocation.memberName}");
}

/// Records with maps are not equal by their contents.
void expectFound(
  SeriesPublishers actual,
  Map<int, String> publishers, {
  required bool isComplete,
}) {
  expect(actual.publishers, publishers);
  expect(actual.isComplete, isComplete);
}

void main() {
  late AppDatabase db;
  final week = DateTime(2026, 12, 16);

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  MetronRepositoryImpl repository(_FakeMetron metron) => MetronRepositoryImpl(
    metron,
    MetronLocalDataSource(db),
    MetronEntityDao(db),
    JunctionDao(db),
    series_index.SeriesNameIndex(db),
  );

  Future<void> storeSeries(int id, int publisherId, String publisher) async {
    await db
        .into(db.metronPublishers)
        .insertOnConflictUpdate(
          MetronPublishersCompanion.insert(
            id: Value(publisherId),
            name: publisher,
          ),
        );
    await db
        .into(db.metronSeries)
        .insert(
          MetronSeriesCompanion.insert(
            id: Value(id),
            name: "Series $id",
            publisherId: Value(publisherId),
          ),
        );
  }

  test("series opened before need no request", () async {
    await storeSeries(1, 10, "DC Comics");
    await storeSeries(2, 20, "Oni Press");
    final metron = _FakeMetron({});

    final publishers = await repository(
      metron,
    ).getSeriesPublishers([1, 2], week: week);

    expectFound(publishers, {1: "DC", 2: "Oni Press"}, isComplete: true);
    expect(metron.asked, isEmpty);
  });

  test("asks one publisher at a time until every series is found", () async {
    await storeSeries(1, 10, "Marvel");
    final metron = _FakeMetron({
      "Marvel": [1, 2],
      "DC Comics": [3],
      "Image": [4],
    });
    final repo = repository(metron);

    final publishers = await repo.getSeriesPublishers([1, 2, 3], week: week);

    const found = {1: "Marvel", 2: "Marvel", 3: "DC"};
    expectFound(publishers, found, isComplete: true);
    expect(metron.asked, ["store Marvel p1", "store DC Comics p1"]);

    // The answers are kept for the week, in a new session too.
    expectFound(
      await repo.getSeriesPublishers([1, 2, 3], week: week),
      found,
      isComplete: true,
    );
    expectFound(
      await repository(metron).getSeriesPublishers([1, 2, 3], week: week),
      found,
      isComplete: true,
    );
    expect(metron.asked, hasLength(2));
  });

  test("a refreshed week looks again at the lists that are older", () async {
    final metron = _FakeMetron({
      "Marvel": [1],
    });
    final repo = repository(metron);
    expectFound(await repo.getSeriesPublishers([1, 5], week: week), {
      1: "Marvel",
    }, isComplete: true);
    final asked = metron.asked.length;

    metron.releases["Marvel"] = [1, 5];
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await MetronLocalDataSource(db).weeklyReleases.store(
      MetronPageCacheKeys.week(week),
      const PagedResponseDto(count: 0, next: null, results: []),
    );

    expectFound(await repo.getSeriesPublishers([1, 5], week: week), {
      1: "Marvel",
      5: "Marvel",
    }, isComplete: true);
    expect(metron.asked.sublist(asked), ["store Marvel p1"]);
  });

  test("a series of no main publisher costs one request each", () async {
    final metron = _FakeMetron({});

    final publishers = await repository(
      metron,
    ).getSeriesPublishers([9], week: week, foc: true);

    expectFound(publishers, {}, isComplete: true);
    expect(metron.asked, [
      for (final publisher in mainPublishers) "foc ${publisher.query} p1",
    ]);
  });

  test("without a connection, what is known is kept", () async {
    await storeSeries(1, 10, "Image");
    final metron = _FakeMetron({})..offline = true;

    final publishers = await repository(
      metron,
    ).getSeriesPublishers([1, 2], week: week);

    // The rest is not taken to be of other publishers.
    expectFound(publishers, {1: "Image"}, isComplete: false);
    expect(metron.asked, hasLength(1));
  });

  test("the largest group comes first and the unknown last", () {
    final groups = groupByPublisher(
      [1, 2, 3, 4, 5, 6],
      seriesOf: (id) => id,
      publishers: {1: "DC", 2: "Marvel", 3: "Marvel", 5: "Image"},
    );

    expect(groups.map((group) => group.name), [
      "Marvel",
      "DC",
      "Image",
      otherPublishers,
    ]);
    expect(groups.map((group) => group.items), [
      [2, 3],
      [1],
      [5],
      [4, 6],
    ]);
  });

  test("those not looked up are named as such, not other publishers", () {
    final groups = groupByPublisher(
      [1, 2],
      seriesOf: (id) => id,
      publishers: {1: "DC"},
      rest: unknownPublishers,
    );

    expect(groups.map((group) => group.name), ["DC", unknownPublishers]);
  });
}
