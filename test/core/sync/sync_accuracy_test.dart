import "dart:async";

import "package:drift/drift.dart" show Value, Variable;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/core/commands/pull_list_command_service.dart";
import "package:takion/src/core/network/remote_page.dart";
import "package:takion/src/core/sync/adapters/adapters.dart";
import "package:takion/src/core/sync/outbox/outbox_executor.dart";
import "package:takion/src/core/sync/outbox/outbox_projection_applier.dart";
import "package:takion/src/core/sync/outbox/outbox_remote_dispatcher.dart";
import "package:takion/src/core/sync/sync_cursor.dart";
import "package:takion/src/core/sync/sync_engine.dart";
import "package:takion/src/data/collection/datasources/remote/metron_collection_remote_data_source.dart";
import "package:takion/src/data/collection/dto/collection_item_dto.dart";
import "package:takion/src/data/collection/dto/collection_stats_dto.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/pull_list/datasources/remote/metron_pull_list_remote_data_source.dart";
import "package:takion/src/data/pull_list/dto/pull_list_dto.dart";
import "package:takion/src/data/wishlist/datasources/remote/metron_wishlist_remote_data_source.dart";
import "package:takion/src/data/wishlist/dto/wishlist_dto.dart";

class _CollectionRemote extends Mock
    implements MetronCollectionRemoteDataSource {}

class _PullListRemote extends Mock implements MetronPullListRemoteDataSource {}

class _WishlistRemote extends Mock implements MetronWishlistRemoteDataSource {}

class _FakeAdapter implements RemoteSyncAdapter {
  _FakeAdapter(this.resource, this._cursorDao);

  @override
  final String resource;
  final dynamic _cursorDao;
  int runs = 0;
  Completer<void>? gate;

  @override
  Future<SyncAdapterResult> sync({
    required String accountId,
    required SyncBudget budget,
    bool forceFullSync = false,
    void Function(int count)? onProgress,
  }) async {
    runs++;
    await gate?.future;
    // ignore: avoid_dynamic_calls
    await _cursorDao.saveCursor(
      accountId: accountId,
      resource: resource,
      cursor: SyncCursorState(watermark: DateTime.now()),
      isComplete: true,
    );
    return SyncAdapterResult(resource: resource);
  }
}

RemotePage<T> _page<T>(List<T> items, {Uri? next}) => RemotePage<T>(
  items: items,
  count: items.length,
  next: next,
  previous: null,
  fetchedAt: DateTime.now().toUtc(),
);

void main() {
  late AppDatabase db;
  late _CollectionRemote collectionRemote;
  late _PullListRemote pullListRemote;
  late _WishlistRemote wishlistRemote;

  final page2 = Uri.parse("https://metron.test/api/?page=2");
  final recently = DateTime.now().toUtc().subtract(const Duration(minutes: 5));

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    collectionRemote = _CollectionRemote();
    pullListRemote = _PullListRemote();
    wishlistRemote = _WishlistRemote();
  });

  tearDown(() => db.close());

  Future<void> seedItem(
    int issueId, {
    String ownership = "owned",
    String? scanId,
  }) => db.libraryItemDao.upsert(
    LibraryItemsCompanion.insert(
      id: "lib-$issueId",
      userId: "local-user",
      metronIssueId: issueId,
      metronSeriesId: 5,
      ownershipStatus: ownership,
      isRead: true,
      metronCollectionId: Value(900 + issueId),
      format: "print",
      lastSeenScanId: Value(scanId),
      createdAt: "2026-01-01T00:00:00.000Z",
      updatedAt: "2026-01-01T00:00:00.000Z",
    ),
  );

  CollectionItemDto remoteItem(
    int issueId, {
    List<CollectionReadDateDto> readDates = const [],
  }) => CollectionItemDto(
    id: 900 + issueId,
    readDates: readDates,
    issueId: issueId,
    seriesId: 5,
    seriesName: "Saga",
    issueNumber: "$issueId",
    isRead: true,
  );

  group("collection scans", () {
    CollectionDeltaAdapter adapter() => CollectionDeltaAdapter(
      db: db,
      remoteDataSource: collectionRemote,
      libraryItemDao: db.libraryItemDao,
      cursorDao: db.syncCursorDao,
    );

    void stubPages(Map<Uri?, RemotePage<CollectionItemDto>> pages) {
      when(
        () => collectionRemote.getCollectionPage(
          pageUrl: any(named: "pageUrl"),
          modifiedGt: any(named: "modifiedGt"),
        ),
      ).thenAnswer((call) async => pages[call.namedArguments[#pageUrl]]!);
    }

    test(
      "keeps the names Metron sends, without replacing known ones",
      () async {
        await db.metronEntityDao.upsertSeriesStub(
          5,
          "Known name",
          issueCount: 9,
        );
        stubPages({
          null: _page([
            remoteItem(1),
            const CollectionItemDto(
              id: 902,
              issueId: 2,
              seriesId: 6,
              seriesName: "Paper Girls",
              issueNumber: "2",
              seriesYearBegan: 2015,
            ),
          ]),
        });
        await adapter().sync(accountId: "local-user", budget: SyncBudget());

        final known = (await db.metronEntityDao.getSeries(5))!;
        expect((known.name, known.issueCount), ("Known name", 9));
        final added = (await db.metronEntityDao.getSeries(6))!;
        expect((added.name, added.yearBegan), ("Paper Girls", 2015));
        expect((await db.metronEntityDao.getIssue(2))!.number, "2");
        expect(await db.libraryItemDao.watchUnnamedSeriesIds().first, isEmpty);
      },
    );

    test("a resumed full scan still removes items deleted on Metron", () async {
      await seedItem(1);
      await seedItem(2);
      stubPages({
        null: _page([remoteItem(1)], next: page2),
        page2: _page([]),
      });

      final first = await adapter().sync(
        accountId: "local-user",
        budget: SyncBudget(maxRequests: 1),
        forceFullSync: true,
      );
      expect(first.isComplete, isFalse);
      expect(await db.libraryItemDao.getByIssueId(2), isNotNull);

      await adapter().sync(accountId: "local-user", budget: SyncBudget());

      expect(await db.libraryItemDao.getByIssueId(1), isNotNull);
      expect(await db.libraryItemDao.getByIssueId(2), isNull);
    });

    test("forcing a full sync during a partial scan deletes nothing it has "
        "not checked", () async {
      await seedItem(1);
      await seedItem(2);
      await db.syncCursorDao.saveCursor(
        accountId: "local-user",
        resource: "collection",
        cursor: SyncCursorState(
          watermark: recently,
          scanId: "partial",
          scanStartedAt: recently,
          nextUrl: page2,
          extra: const {"isFullScan": false},
        ),
        isComplete: false,
      );
      stubPages({
        null: _page([remoteItem(1), remoteItem(2)]),
        page2: _page([]),
      });

      await adapter().sync(
        accountId: "local-user",
        budget: SyncBudget(),
        forceFullSync: true,
      );

      expect(await db.libraryItemDao.getItemCount(), 2);
    });

    void stubCount(int Function() count) =>
        when(() => collectionRemote.getCollectionStats()).thenAnswer(
          (_) async => CollectionStatsDto(
            totalItems: count(),
            totalQuantity: count(),
            readCount: 0,
            unreadCount: 0,
          ),
        );

    Future<void> saveCursor({DateTime? countCheckedAt}) =>
        db.syncCursorDao.saveCursor(
          accountId: "local-user",
          resource: "collection",
          cursor: SyncCursorState(
            watermark: recently,
            extra: {
              "readDates": "stored",
              if (countCheckedAt != null)
                "countCheckedAt": countCheckedAt.toIso8601String(),
            },
          ),
          isComplete: true,
        );

    test("a lower count on Metron leads to a full check, once", () async {
      await seedItem(1);
      await seedItem(2);
      await saveCursor();
      stubCount(() => 1);
      when(
        () => collectionRemote.getCollectionPage(
          pageUrl: any(named: "pageUrl"),
          modifiedGt: any(named: "modifiedGt"),
        ),
      ).thenAnswer(
        (call) async => _page(
          call.namedArguments[#modifiedGt] == null ? [remoteItem(1)] : [],
        ),
      );

      await adapter().sync(accountId: "local-user", budget: SyncBudget());
      expect(await db.libraryItemDao.getByIssueId(1), isNotNull);
      expect(await db.libraryItemDao.getByIssueId(2), isNull);

      clearInteractions(collectionRemote);
      await adapter().sync(accountId: "local-user", budget: SyncBudget());
      verifyNever(() => collectionRemote.getCollectionStats());
      verify(
        () => collectionRemote.getCollectionPage(
          modifiedGt: any(named: "modifiedGt"),
        ),
      ).called(1);
    });

    test(
      "a lasting difference in counts does not repeat full checks",
      () async {
        await seedItem(1);
        // Metron holds issue 1 twice.
        stubCount(() => 2);
        stubPages({
          null: _page([remoteItem(1)]),
        });
        await adapter().sync(
          accountId: "local-user",
          budget: SyncBudget(),
          forceFullSync: true,
        );
        final cursor = await db.syncCursorDao.loadCursor(
          "local-user",
          "collection",
        );
        await db.syncCursorDao.saveCursor(
          accountId: "local-user",
          resource: "collection",
          cursor: cursor.copyWith(
            extra: {
              ...cursor.extra,
              "countCheckedAt": DateTime.now()
                  .toUtc()
                  .subtract(const Duration(days: 2))
                  .toIso8601String(),
            },
          ),
          isComplete: true,
        );
        clearInteractions(collectionRemote);

        await adapter().sync(accountId: "local-user", budget: SyncBudget());

        verify(() => collectionRemote.getCollectionStats()).called(1);
        verify(
          () => collectionRemote.getCollectionPage(
            modifiedGt: any(named: "modifiedGt"),
          ),
        ).called(1);
      },
    );

    test("an empty answer does not clear the library", () async {
      await seedItem(1);
      stubCount(() => 1);
      stubPages({null: _page([])});

      final result = await adapter().sync(
        accountId: "local-user",
        budget: SyncBudget(),
        forceFullSync: true,
      );

      expect(result.isSuccess, isFalse);
      expect(await db.libraryItemDao.getByIssueId(1), isNotNull);
    });

    CollectionReadDateDto read(int id, String date) =>
        CollectionReadDateDto(id: id, readDate: date);

    Future<List<String>> storedReads() async =>
        (await db.readLogDao.getByItemIds([
          "lib-1",
        ])).map((log) => log.id).toList()..sort();

    Future<void> syncReads(
      List<CollectionReadDateDto> readDates, {
      bool full = true,
    }) async {
      stubCount(() => 1);
      stubPages({
        null: _page([remoteItem(1, readDates: readDates)]),
      });
      final result = await adapter().sync(
        accountId: "local-user",
        budget: SyncBudget(),
        forceFullSync: full,
      );
      expect(result.isSuccess, isTrue, reason: result.errorMessage);
    }

    test("stores when comics were read, according to Metron", () async {
      await syncReads([
        read(2, "2026-03-04T12:00:00Z"),
        read(1, "2025-01-02T12:00:00Z"),
      ]);

      final item = await db.libraryItemDao.getByIssueId(1);
      expect(item!.firstReadAt, "2025-01-02T12:00:00Z");
      expect(await storedReads(), ["metron-1", "metron-2"]);

      // One was removed on Metron.
      await syncReads([read(1, "2025-01-02T12:00:00Z")]);
      expect(await storedReads(), ["metron-1"]);

      // The other is removed here, which must outlast a sync.
      await db.readLogDao.deleteById("metron-1");
      await syncReads([read(1, "2025-01-02T12:00:00Z")]);
      expect(await storedReads(), isEmpty);
    });

    test("a read sent from this device is not stored twice", () async {
      await seedItem(1);
      await db.readLogDao.insert(
        LibraryReadLogsCompanion.insert(
          id: "mine",
          userId: "local-user",
          collectionItemId: "lib-1",
          readAt: "2026-03-04T12:30:00.000Z",
          createdAt: "2026-03-04T12:30:00.000Z",
        ),
      );
      await syncReads([read(1, "2026-03-04T12:30:00Z")]);
      expect(await storedReads(), ["mine"]);
    });

    test("a read on an unknown date comes back without one", () async {
      await syncReads([read(1, "2012-03-14T12:34:56Z")]);
      final item = (await db.libraryItemDao.getByIssueId(1))!;
      expect(item.isRead, isTrue);
      expect(item.firstReadAt, isNull);
      expect(await storedReads(), isEmpty);
    });

    test("a read whose date was corrected here does not come back", () async {
      await syncReads([read(1, "2026-03-04T12:00:00.250Z")]);
      await CollectionCommandService(
        db,
      ).changeReadDate(issueId: 1, logId: "metron-1", to: null);
      await db.delete(db.outboxOperations).go();
      await db.libraryItemDao.updateSyncStatus("lib-1", "synced");

      await syncReads([read(1, "2026-03-04T12:00:00.250Z")]);
      final item = (await db.libraryItemDao.getByIssueId(1))!;
      expect(item.isRead, isTrue);
      expect(item.firstReadAt, isNull);
      expect(await storedReads(), isEmpty);
    });

    test("an account synced before read dates were kept is scanned in full, "
        "once", () async {
      await db.syncCursorDao.saveCursor(
        accountId: "local-user",
        resource: "collection",
        cursor: SyncCursorState(watermark: recently),
        isComplete: true,
      );
      DateTime? modifiedAfter() =>
          verify(
                () => collectionRemote.getCollectionPage(
                  modifiedGt: captureAny(named: "modifiedGt"),
                ),
              ).captured.single
              as DateTime?;

      await syncReads([read(1, "2026-03-04T12:00:00Z")], full: false);
      expect(modifiedAfter(), isNull);
      expect(await storedReads(), ["metron-1"]);

      await syncReads([], full: false);
      expect(modifiedAfter(), isNotNull);
    });

    test("an issue that was only read does not become owned", () async {
      await seedItem(1, ownership: "not_owned");
      stubPages({
        null: _page([remoteItem(1), remoteItem(3)]),
      });

      await adapter().sync(accountId: "local-user", budget: SyncBudget());

      final read = await db.libraryItemDao.getByIssueId(1);
      final added = await db.libraryItemDao.getByIssueId(3);
      expect(read!.ownershipStatus, "not_owned");
      expect(added!.ownershipStatus, "owned");
    });
  });

  group("pull list window", () {
    test("a resumed scan keeps issues from pages it already fetched, and "
        "leaves unchanged rows alone", () async {
      final storeDate = DateTime.now().toUtc().add(const Duration(days: 3));
      PullListIssueDto issue(int id) => PullListIssueDto(
        id: 70 + id,
        issueId: id,
        seriesId: 5,
        seriesName: "Saga",
        issueNumber: "$id",
        storeDate: storeDate.toIso8601String().split("T").first,
      );
      when(
        () => pullListRemote.getPullListIssuesPage(
          pageUrl: any(named: "pageUrl"),
          storeDateAfter: any(named: "storeDateAfter"),
          storeDateBefore: any(named: "storeDateBefore"),
        ),
      ).thenAnswer(
        (call) async => call.namedArguments[#pageUrl] == null
            ? _page([issue(1)], next: page2)
            : _page([issue(2)]),
      );
      Future<SyncAdapterResult> sync(int requests) =>
          PullIssuesWindowAdapter(
            db: db,
            remoteDataSource: pullListRemote,
            pullListDao: db.pullListDao,
            cursorDao: db.syncCursorDao,
          ).sync(
            accountId: "local-user",
            budget: SyncBudget(maxRequests: requests),
          );

      await sync(1);
      await sync(5);
      expect(await db.pullListDao.getByIssueIds([1, 2]), hasLength(2));

      final again = await sync(5);
      expect(again.itemsFetched, 2);
      expect(again.itemsUpdated, 0);
    });
  });

  test("a wishlist removal waiting to be sent is not undone", () async {
    await db.wishlistDao.upsert(
      WishlistItemsCompanion.insert(
        id: const Value(800),
        issueId: 1,
        seriesId: 5,
        seriesName: "Saga",
        issueNumber: "1",
        createdAt: "2026-01-01T00:00:00.000Z",
        updatedAt: "2026-01-01T00:00:00.000Z",
      ),
    );
    await db.wishlistDao.applyOptimisticDeleteByIssueId(1);
    when(
      () => wishlistRemote.getWishListPage(pageUrl: any(named: "pageUrl")),
    ).thenAnswer(
      (_) async => _page([
        const WishListItemDto(
          id: 800,
          issueId: 1,
          seriesId: 5,
          seriesName: "Saga",
          issueNumber: "1",
        ),
      ]),
    );

    await WishlistSnapshotAdapter(
      db: db,
      remoteDataSource: wishlistRemote,
      wishlistDao: db.wishlistDao,
      cursorDao: db.syncCursorDao,
    ).sync(accountId: "local-user", budget: SyncBudget());

    expect(await db.wishlistDao.getByIssueId(1), isNull);
  });

  test("a wishlist sync keeps what Metron's list leaves out", () async {
    await db.wishlistDao.upsert(
      WishlistItemsCompanion.insert(
        id: const Value(800),
        issueId: 1,
        seriesId: 5,
        seriesName: "Saga",
        issueNumber: "1",
        notes: const Value("The first printing"),
        syncStatus: const Value("synced"),
        createdAt: "2026-01-01T00:00:00.000Z",
        updatedAt: "2026-01-01T00:00:00.000Z",
      ),
    );
    when(
      () => wishlistRemote.getWishListPage(pageUrl: any(named: "pageUrl")),
    ).thenAnswer(
      (_) async => _page([
        const WishListItemDto(
          id: 800,
          issueId: 1,
          seriesId: 5,
          seriesName: "Saga",
          issueNumber: "1",
        ),
      ]),
    );

    await WishlistSnapshotAdapter(
      db: db,
      remoteDataSource: wishlistRemote,
      wishlistDao: db.wishlistDao,
      cursorDao: db.syncCursorDao,
    ).sync(accountId: "local-user", budget: SyncBudget());

    final item = await db.wishlistDao.getByIssueId(1);
    expect(item!.notes, "The first printing");
  });

  group("engine", () {
    late SyncEngine engine;
    late Map<String, _FakeAdapter> adapters;

    setUp(() {
      adapters = {
        for (final name in [
          "collection",
          "pull_series",
          "wishlist",
          "pull_issues",
        ])
          name: _FakeAdapter(name, db.syncCursorDao),
      };
      engine = SyncEngine(
        leaseDao: db.syncLeaseDao,
        jobDao: db.syncJobDao,
        outboxDao: db.outboxDao,
        cursorDao: db.syncCursorDao,
        outboxExecutor: OutboxExecutor(
          db: db,
          outboxDao: db.outboxDao,
          dispatcher: OutboxRemoteDispatcher(
            collectionRemote: collectionRemote,
            pullListRemote: pullListRemote,
            wishlistRemote: wishlistRemote,
          ),
          projectionApplier: OutboxProjectionApplier(db),
        ),
        adapters: adapters.values.toList(),
      );
    });

    tearDown(() => engine.dispose());

    Map<String, int> runs() => adapters.map((k, v) => MapEntry(k, v.runs));

    test("sending an edit does not fetch everything again", () async {
      await seedItem(1);
      when(
        () => collectionRemote.updateCollectionItem(901, {"rating": 4}),
      ).thenAnswer((_) async => remoteItem(1));
      await CollectionCommandService(
        db,
      ).addToCollection(issueId: 1, seriesId: 5, isRead: true, rating: 4);

      final result = await engine.requestSync(
        reason: "outbox_pending",
        pull: SyncPull.none,
      );

      expect(result.outboxResult!.completedCount, 1);
      expect(runs().values, everyElement(0));
    });

    test("subscribing refreshes only the pull list", () async {
      when(() => pullListRemote.addSeriesToPullList(5)).thenAnswer(
        (_) async =>
            const PullListSeriesDto(id: 70, seriesId: 5, seriesName: "Saga"),
      );
      await PullListCommandService(db).subscribe(seriesId: 5);

      await engine.requestSync(reason: "outbox_pending", pull: SyncPull.none);

      expect(runs(), {
        "collection": 0,
        "pull_series": 0,
        "wishlist": 0,
        "pull_issues": 1,
      });
    });

    test("automatic syncs skip fresh lists, manual ones do not", () async {
      await engine.requestSync(reason: "launch", pull: SyncPull.ifStale);
      expect(runs().values, everyElement(1));

      await engine.requestSync(reason: "resume", pull: SyncPull.ifStale);
      expect(runs(), {
        "collection": 2,
        "pull_series": 1,
        "wishlist": 1,
        "pull_issues": 1,
      });

      await engine.requestSync(reason: "manual");
      expect(runs()["wishlist"], 2);
    });

    test("automatic syncs read the whole lists again after 3 hours", () async {
      Future<void> age(Duration age) => db.customUpdate(
        "UPDATE sync_cursors SET updated_at = ?",
        variables: [Variable(DateTime.now().subtract(age))],
        updates: {db.syncCursors},
      );

      await engine.requestSync(reason: "launch", pull: SyncPull.ifStale);
      // Read 2 hours ago: still fresh enough for a return to the app.
      await age(const Duration(hours: 2));
      await engine.requestSync(reason: "resume", pull: SyncPull.ifStale);
      expect(runs()["pull_series"], 1);
      expect(runs()["wishlist"], 1);

      await age(const Duration(hours: 4));
      await engine.requestSync(reason: "resume", pull: SyncPull.ifStale);
      expect(runs()["pull_series"], 2);
      expect(runs()["wishlist"], 2);
    });

    test("overlapping requests share one run", () async {
      final gate = adapters["collection"]!.gate = Completer<void>();
      final first = engine.requestSync(reason: "manual");
      final second = engine.requestSync(reason: "manual");
      await pumpEventQueue();
      gate.complete();
      await Future.wait([first, second]);

      expect(runs().values, everyElement(1));
    });
  });
}
