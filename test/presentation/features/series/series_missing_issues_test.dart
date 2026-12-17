import "package:dio/dio.dart";
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/catalog/datasources/local/metron_local_data_source.dart";
import "package:takion/src/data/catalog/datasources/local/series_name_index.dart"
    as series_index;
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/catalog/repositories/metron_repository_impl.dart";
import "package:takion/src/data/common/drift/daos/junction_dao.dart";
import "package:takion/src/data/common/drift/daos/metron_entity_dao.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/series/providers/series_details_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// A series of 150 issues, over two pages.
class _FakeMetron implements MetronRemoteDataSource {
  final asked = <int>[];

  @override
  Future<PagedResponseDto<IssueListDto>> getSeriesIssueList(
    int seriesId, {
    int page = 1,
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
    CancelToken? cancelToken,
  }) async {
    asked.add(page);
    final first = (page - 1) * 100 + 1;
    final last = page == 1 ? 100 : 150;
    return PagedResponseDto(
      count: 150,
      next: page == 1 ? "https://metron.cloud/api/issue/?page=2" : null,
      results: [
        for (var id = first; id <= last; id++)
          IssueListDto(
            id: id,
            number: "$id",
            image: null,
            series: const IssueListSeriesDto(
              id: 5,
              name: "Saga",
              volume: 1,
              yearBegan: 2012,
            ),
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError("${invocation.memberName}");
}

void main() {
  late AppDatabase db;
  late _FakeMetron metron;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    metron = _FakeMetron();
  });
  tearDown(() => db.close());

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        metronRepositoryProvider.overrideWithValue(
          MetronRepositoryImpl(
            metron,
            MetronLocalDataSource(db),
            MetronEntityDao(db),
            JunctionDao(db),
            series_index.SeriesNameIndex(db),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> addItem(
    int issueId, {
    required bool owned,
    bool read = false,
  }) async {
    await db.customStatement(
      "INSERT INTO library_items (id, user_id, metron_issue_id, "
      "metron_series_id, ownership_status, is_read, format, created_at, "
      "updated_at) VALUES (?, 'local-user', ?, 5, ?, ?, 'print', "
      "'2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z')",
      ["lib-$issueId", issueId, owned ? "owned" : "wishlist", read ? 1 : 0],
    );
    db.markTablesUpdated({db.libraryItems});
  }

  Future<List<IssueList>> missing(ProviderContainer container) async {
    final subscription = container.listen(
      seriesMissingIssuesProvider(5),
      (_, _) {},
    );
    for (var i = 0; i < 50; i++) {
      if (subscription.read() case AsyncData(:final value)) {
        subscription.close();
        return value;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail("Missing issues never loaded: ${subscription.read()}");
  }

  test("are those neither owned nor read, over every page", () async {
    await addItem(1, owned: true);
    await addItem(2, owned: false, read: true);
    await addItem(120, owned: true);

    final ids = [for (final issue in await missing(container())) issue.id];

    expect(ids, hasLength(147));
    expect(ids, isNot(contains(1)));
    expect(ids, isNot(contains(2)));
    expect(ids, isNot(contains(120)));
    expect(ids, contains(150));
  });

  test(
    "are kept on the device, so a later visit asks Metron nothing",
    () async {
      await missing(container());
      expect(metron.asked, [1, 2]);

      await missing(container());
      expect(metron.asked, [1, 2]);
    },
  );

  test("an issue that is collected leaves the list at once", () async {
    final c = container();
    final subscription = c.listen(seriesMissingIssuesProvider(5), (_, _) {});
    await missing(c);
    await addItem(3, owned: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final ids = [for (final issue in subscription.read().value!) issue.id];
    expect(ids, isNot(contains(3)));
    expect(metron.asked, [1, 2]);
  });
}
