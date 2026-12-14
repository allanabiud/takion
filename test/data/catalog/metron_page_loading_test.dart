import "dart:async";

import "package:dio/dio.dart";
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/catalog/datasources/local/metron_local_data_source.dart";
import "package:takion/src/data/catalog/datasources/local/series_name_index.dart"
    as series_index;
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/catalog/repositories/metron_repository_impl.dart";
import "package:takion/src/data/common/drift/daos/junction_dao.dart";
import "package:takion/src/data/common/drift/daos/metron_entity_dao.dart";
import "package:takion/src/data/common/drift/database.dart";

typedef _Answer =
    FutureOr<PagedResponseDto<IssueListDto>> Function(
      int page,
      CancelToken? cancelToken,
    );

class _FakeMetron implements MetronRemoteDataSource {
  _FakeMetron(this.answer);

  _Answer answer;
  int calls = 0;

  Future<PagedResponseDto<IssueListDto>> _respond(
    int page,
    CancelToken? cancelToken,
  ) async {
    calls++;
    return answer(page, cancelToken);
  }

  @override
  Future<PagedResponseDto<IssueListDto>> searchIssues(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _respond(page, cancelToken);

  @override
  Future<PagedResponseDto<IssueListDto>> getWeeklyReleases(
    DateTime date, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _respond(page, cancelToken);

  @override
  Future<Response<dynamic>> getArcDetails(int arcId) async {
    calls++;
    throw _offline();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError("${invocation.memberName}");
}

DioException _offline() => DioException(
  requestOptions: RequestOptions(path: "/"),
  type: DioExceptionType.connectionError,
);

PagedResponseDto<IssueListDto> _issues(
  List<int> ids, {
  int? count,
  String? next,
}) => PagedResponseDto(
  count: count ?? ids.length,
  next: next,
  results: [
    for (final id in ids)
      IssueListDto(id: id, number: "$id", series: null, image: null),
  ],
);

void main() {
  late AppDatabase db;
  late DateTime now;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    now = DateTime.now();
  });

  tearDown(() async {
    await db.customStatement("SELECT 1");
    await db.close();
  });

  MetronRepositoryImpl repository(_FakeMetron metron) => MetronRepositoryImpl(
    metron,
    MetronLocalDataSource(db),
    MetronEntityDao(db),
    JunctionDao(db),
    series_index.SeriesNameIndex(db),
    now: () => now,
  );

  test("a fresh page is not fetched again", () async {
    final metron = _FakeMetron(
      (page, _) => _issues(
        [page],
        count: 2,
        next: page == 1 ? "https://metron.example/issue/?page=2" : null,
      ),
    );
    final repo = repository(metron);

    await repo.searchIssues("saga");
    final again = await repo.searchIssues("saga");
    expect(again.results.map((issue) => issue.id), [1]);
    expect(again.hasNext, isTrue);
    expect(metron.calls, 1);

    final second = await repo.searchIssues("saga", page: 2);
    expect(second.results.map((issue) => issue.id), [2]);
    expect(metron.calls, 2);
  });

  test("a search without matches is not repeated", () async {
    final metron = _FakeMetron((_, _) => _issues([]));
    final repo = repository(metron);

    await repo.searchIssues("nothing");
    expect((await repo.searchIssues("nothing")).results, isEmpty);
    expect(metron.calls, 1);
  });

  test("a page that does not exist is not stored", () async {
    final metron = _FakeMetron((_, _) => _issues([], count: 40));
    final repo = repository(metron);

    await repo.searchIssues("saga", page: 9);
    await repo.searchIssues("saga", page: 9);
    expect(metron.calls, 2);
  });

  test("an old page shows at once and is replaced afterwards", () async {
    final metron = _FakeMetron((_, _) => _issues([1]));
    final repo = repository(metron);
    await repo.searchIssues("saga");

    now = now.add(const Duration(days: 60));
    final refreshed = Completer<CancelToken?>();
    metron.answer = (_, cancelToken) {
      refreshed.complete(cancelToken);
      return _issues([2]);
    };
    final page = await repo.searchIssues("saga", cancelToken: CancelToken());
    expect(page.results.map((issue) => issue.id), [1]);
    // Leaving the page must not stop it.
    expect(await refreshed.future, isNull);
    await pumpEventQueue();
    expect((await repo.searchIssues("saga")).results.map((issue) => issue.id), [
      2,
    ]);
  });

  test("without a connection an empty old search stays empty", () async {
    final metron = _FakeMetron((_, _) => _issues([]));
    final repo = repository(metron);
    await repo.searchIssues("nothing");

    now = now.add(const Duration(days: 60));
    metron.answer = (_, _) => throw _offline();
    expect((await repo.searchIssues("nothing")).results, isEmpty);
    await expectLater(
      repo.searchIssues("nothing", forceRefresh: true),
      throwsA(isA<DioException>()),
    );
  });

  test("two who ask at once share a request", () async {
    final answer = Completer<PagedResponseDto<IssueListDto>>();
    final metron = _FakeMetron((_, _) => answer.future);
    final repo = repository(metron);

    final both = Future.wait([
      repo.searchIssues("saga"),
      repo.searchIssues("saga"),
    ]);
    await pumpEventQueue();
    answer.complete(_issues([1]));
    expect((await both).map((page) => page.count), [1, 1]);
    expect(metron.calls, 1);
  });

  test("one who leaves does not cancel it for the other", () async {
    final first = Completer<PagedResponseDto<IssueListDto>>();
    late final _FakeMetron metron;
    metron = _FakeMetron(
      (_, _) => metron.calls == 1 ? first.future : _issues([1]),
    );
    final repo = repository(metron);

    final left = repo.searchIssues("saga");
    final stayed = repo.searchIssues("saga");
    unawaited(left.then((_) {}, onError: (_) {}));
    await pumpEventQueue();
    first.completeError(
      DioException(
        requestOptions: RequestOptions(path: "/"),
        type: DioExceptionType.cancel,
      ),
    );
    expect((await stayed).results.map((issue) => issue.id), [1]);
  });

  test("a week is stored with all of its pages", () async {
    final metron = _FakeMetron(
      (page, _) => _issues(
        [page],
        count: 2,
        next: page == 1 ? "https://metron.example/issue/?page=2" : null,
      ),
    );
    final repo = repository(metron);
    final week = DateTime(2026, 9, 30);

    expect((await repo.getWeeklyReleasesForDate(week)).map((i) => i.id), [
      1,
      2,
    ]);
    expect((await repo.getWeeklyReleasesForDate(week)).map((i) => i.id), [
      1,
      2,
    ]);
    expect(metron.calls, 2);
  });

  test("details without a connection show what is known", () async {
    final repo = repository(_FakeMetron((_, _) => _issues([])));
    await expectLater(repo.getArcDetails(7), throwsA(isA<DioException>()));

    await db.customStatement(
      "INSERT INTO metron_arcs (id, name, is_fully_hydrated) "
      "VALUES (7, 'Court of Owls', 0)",
    );
    expect((await repo.getArcDetails(7)).name, "Court of Owls");
  });
}
