import "dart:async";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  group("SeriesCoverFetcher", () {
    late List<int> started;
    late Map<int, Completer<void>> pending;
    late SeriesCoverFetcher fetcher;

    setUp(() {
      started = [];
      pending = {};
      fetcher = SeriesCoverFetcher((id) {
        started.add(id);
        return (pending[id] = Completer<void>()).future;
      });
    });

    tearDown(() => fetcher.dispose());

    test("runs two at a time and skips series that scrolled away", () async {
      [1, 2, 3, 4].forEach(fetcher.request);
      expect(started, [1, 2]);

      fetcher.cancel(3);
      pending[1]!.complete();
      await pumpEventQueue();

      expect(started, [1, 2, 4]);
    });

    test("keeps a series that something else still shows", () async {
      [1, 2].forEach(fetcher.request);
      final (first, second) = (Object(), Object());
      fetcher
        ..request(3, first)
        ..request(3, second)
        ..cancel(3, first);
      pending[1]!.complete();
      await pumpEventQueue();
      expect(started, [1, 2, 3]);
    });

    test("does not ask again for a series it has fetched", () async {
      fetcher
        ..request(1)
        ..request(1);
      pending[1]!.complete();
      await pumpEventQueue();
      fetcher.request(1);

      expect(started, [1]);
    });

    test("fetch completes when the series has been fetched", () async {
      var isDone = false;
      unawaited(fetcher.fetch(1).then((_) => isDone = true));
      await pumpEventQueue();
      expect(isDone, isFalse);

      pending[1]!.complete();
      await pumpEventQueue();
      expect(isDone, isTrue);
      await fetcher.fetch(1);
      expect(started, [1]);
    });

    test("retries a failure a limited number of times", () {
      fakeAsync((async) {
        fetcher.request(1);
        for (var i = 0; i < 5; i++) {
          if (!pending[1]!.isCompleted) pending[1]!.completeError("offline");
          async.elapse(const Duration(minutes: 1));
        }
        expect(started, hasLength(3));
      });
    });
  });

  group("cover lookup", () {
    late AppDatabase db;
    late List<int> fetched;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      fetched = [];
      container = ProviderContainer(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          seriesCoverFetcherProvider.overrideWithValue(
            SeriesCoverFetcher((id) async => fetched.add(id)),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<void> addIssue(int id, {String? image, String? coverDate}) =>
        db.metronEntityDao.upsertIssueStubsBatch([
          MetronIssuesCompanion.insert(
            id: Value(id),
            number: "$id",
            seriesId: const Value(5),
            imageUrl: Value(image),
            coverDate: Value(coverDate),
          ),
        ]);

    test("uses the first issue that has an image, without a request", () async {
      await addIssue(1, coverDate: "2020-01-01");
      await addIssue(2, image: "undated.jpg");
      await addIssue(3, image: "march.jpg", coverDate: "2020-03-01");
      await addIssue(4, image: "february.jpg", coverDate: "2020-02-01");

      container.listen(seriesCoverImageProvider(5), (_, _) {});
      final cover = await container.read(seriesCoverImageProvider(5).future);
      await pumpEventQueue();

      expect(cover, "february.jpg");
      expect(fetched, isEmpty);
    });

    test("fetches once for a missing cover and count, then shows it", () async {
      container
        ..listen(seriesCoverImageProvider(5), (_, _) {})
        ..listen(cachedSeriesIssueCountProvider(5), (_, _) {});
      expect(await container.read(seriesCoverImageProvider(5).future), isNull);
      await container.read(cachedSeriesIssueCountProvider(5).future);
      await pumpEventQueue();
      expect(fetched, [5]);

      await addIssue(1, image: "one.jpg");
      await pumpEventQueue();
      expect(container.read(seriesCoverImageProvider(5)).value, "one.jpg");
      expect(fetched, [5]);
    });

    test("library lists get covers without a lookup per series", () async {
      await db.metronEntityDao.upsertSeriesStubsBatch([
        MetronSeriesCompanion.insert(id: const Value(5), name: "Saga"),
      ]);
      await db.libraryItemDao.upsert(
        LibraryItemsCompanion.insert(
          id: "lib-1",
          userId: "local-user",
          metronIssueId: 1,
          metronSeriesId: 5,
          ownershipStatus: "owned",
          isRead: false,
          format: "print",
          createdAt: "2026-01-01T00:00:00.000Z",
          updatedAt: "2026-01-01T00:00:00.000Z",
        ),
      );
      await db.customStatement(
        "INSERT INTO metron_issues (id, number, series_id, image_url, "
        "is_fully_hydrated) VALUES (1, '1', 5, 'one.jpg', 0)",
      );

      final rows = await db.libraryItemDao.getSeriesSummaries(Shelf.collected);
      expect(rows.single.computedCoverUrl, "one.jpg");
    });
  });

  test("a comic without a cover gets it from its series", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    // As a first sync leaves it.
    await db
        .into(db.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: const Value(7),
            number: "7",
            seriesId: const Value(1),
          ),
        );
    final asked = <int>[];
    final container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        seriesCoverFetcherProvider.overrideWithValue(
          SeriesCoverFetcher((id) async {
            asked.add(id);
            await (db.update(
              db.metronIssues,
            )..where((t) => t.id.equals(7))).write(
              const MetronIssuesCompanion(imageUrl: Value("https://x/7.jpg")),
            );
          }),
        ),
      ],
    );
    addTearDown(container.dispose);

    final covers = <String?>[];
    container.listen(
      issueCoverImageProvider((issueId: 7, seriesId: 1)),
      (_, next) => covers.add(next.value),
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(covers.last, "https://x/7.jpg");
    expect(asked, [1]);
  });
}
