import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:dio/dio.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/core/commands/issue_undo_service.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/commands/pull_list_command_service.dart";
import "package:takion/src/core/commands/wishlist_command_service.dart";
import "package:takion/src/core/sync/adapters/remote_sync_adapter.dart";
import "package:takion/src/core/sync/metron_sync_manager.dart";
import "package:takion/src/core/sync/outbox/outbox_executor.dart";
import "package:takion/src/core/sync/outbox/outbox_projection_applier.dart";
import "package:takion/src/core/sync/outbox/outbox_remote_dispatcher.dart";
import "package:takion/src/core/sync/outbox/queue_unsent_library.dart";
import "package:takion/src/core/sync/sync_engine.dart";
import "package:takion/src/data/collection/datasources/remote/metron_collection_remote_data_source_impl.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/pull_list/datasources/remote/metron_pull_list_remote_data_source_impl.dart";
import "package:takion/src/data/wishlist/datasources/remote/metron_wishlist_remote_data_source_impl.dart";

class _MockAdapter extends Mock implements HttpClientAdapter {}

class _Request {
  _Request(this.method, this.path, this.data);
  final String method;
  final String path;
  final Object? data;

  @override
  String toString() => "$method $path $data";
}

class _SlowAdapter implements RemoteSyncAdapter {
  _SlowAdapter(this.resource, this.onSync);

  @override
  final String resource;
  final Future<void> Function() onSync;

  @override
  Future<SyncAdapterResult> sync({
    required String accountId,
    required SyncBudget budget,
    bool forceFullSync = false,
    void Function(int count)? onProgress,
  }) async {
    await onSync();
    return SyncAdapterResult(resource: resource);
  }
}

/// Runs real commands through the real dispatcher and data sources, so a
/// mismatch between what is queued and what is sent cannot go unnoticed.
void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  late AppDatabase db;
  late OutboxExecutor executor;
  late CollectionCommandService collection;
  late WishlistCommandService wishlist;
  late PullListCommandService pullList;
  late List<_Request> requests;
  late Map<String, (int, String)> responses;
  Future<void> Function()? onRequest;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    requests = [];
    onRequest = null;
    responses = {
      "POST collection/scrobble/": (201, '{"id": 900, "is_read": true}'),
      "POST collection/add/": (201, '{"id": 900, "issue": {"id": 7}}'),
      "PATCH collection/900/": (200, '{"id": 900}'),
      "DELETE collection/900/": (204, ""),
      "POST wish_list/items/add/": (201, '{"id": 800, "issue": {"id": 7}}'),
      "DELETE wish_list/items/800/remove/": (204, ""),
      "POST pull_list/series/add/": (201, '{"id": 700, "series": {"id": 5}}'),
      "DELETE pull_list/series/5/remove/": (204, ""),
    };
    final adapter = _MockAdapter();
    when(() => adapter.fetch(any(), any(), any())).thenAnswer((call) async {
      final options = call.positionalArguments.first as RequestOptions;
      requests.add(_Request(options.method, options.path, options.data));
      await onRequest?.call();
      final (status, body) =
          responses["${options.method} ${options.path}"] ??
          (404, '{"detail": "Not found."}');
      return ResponseBody.fromString(
        body,
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final dio = Dio(BaseOptions(baseUrl: "https://metron.test/api/"))
      ..httpClientAdapter = adapter;

    collection = CollectionCommandService(db);
    wishlist = WishlistCommandService(db);
    pullList = PullListCommandService(db);
    executor = OutboxExecutor(
      db: db,
      outboxDao: db.outboxDao,
      dispatcher: OutboxRemoteDispatcher(
        collectionRemote: MetronCollectionRemoteDataSourceImpl(dio),
        pullListRemote: MetronPullListRemoteDataSourceImpl(dio),
        wishlistRemote: MetronWishlistRemoteDataSourceImpl(dio),
      ),
      projectionApplier: OutboxProjectionApplier(db),
    );
  });

  tearDown(() => db.close());

  Future<OutboxDrainResult> drain() => executor.drain(accountId: "local-user");
  Future<LibraryItem?> libraryItem() => db.libraryItemDao.getById("lib-7");

  Future<void> seedSyncedItem({bool isRead = false}) =>
      db.libraryItemDao.upsert(
        LibraryItemsCompanion.insert(
          id: "lib-7",
          userId: "local-user",
          metronIssueId: 7,
          metronSeriesId: 5,
          ownershipStatus: "owned",
          isRead: isRead,
          metronCollectionId: const Value(900),
          syncStatus: const Value("synced"),
          quantityOwned: const Value(1),
          format: "print",
          createdAt: "2026-01-01T00:00:00.000Z",
          updatedAt: "2026-01-01T00:00:00.000Z",
        ),
      );

  group("a sync the user starts", () {
    Future<OutboxOperation> operation() =>
        db.select(db.outboxOperations).getSingle();

    SyncEngine engineWith(List<RemoteSyncAdapter> adapters) {
      final engine = SyncEngine(
        leaseDao: db.syncLeaseDao,
        jobDao: db.syncJobDao,
        outboxDao: db.outboxDao,
        outboxExecutor: executor,
        adapters: adapters,
      );
      addTearDown(engine.dispose);
      return engine;
    }

    test("sends changes that are held for Undo", () async {
      await seedSyncedItem();
      await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
      await IssueUndoService(db).hold(7, time: const Duration(minutes: 5));
      final manager = MetronSyncManager(syncEngine: engineWith(const []));
      addTearDown(manager.dispose);

      await manager.syncAll(automatic: true);
      expect(requests, isEmpty);

      await manager.syncAll();
      expect(requests.single.path, "collection/scrobble/");
    });

    test("does not cut short a pause that Metron asked for", () async {
      await seedSyncedItem();
      await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
      final until = DateTime.now().toUtc().add(const Duration(minutes: 5));
      await db.outboxDao.finishAttempt(
        (await operation()).id,
        state: OutboxState.retry,
        notBefore: until,
        errorCode: "429",
        errorMessage: "",
      );
      await db.outboxDao.releaseWaitingEntries();
      expect((await operation()).notBefore, isNotNull);
    });

    test("sends changes made while a list was loading", () async {
      await seedSyncedItem();
      final log = <String>[];
      onRequest = () async => log.add("sent");
      final engine = engineWith([
        _SlowAdapter("collection", () async {
          await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
          log.add("collection");
        }),
        _SlowAdapter("wishlist", () async => log.add("wishlist")),
      ]);
      await engine.requestSync(reason: "manual");
      expect(log, ["collection", "sent", "wishlist"]);
    });

    test("does not keep trying when Metron refuses the token", () async {
      responses["POST collection/scrobble/"] = (401, "{}");
      await seedSyncedItem();
      await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
      final engine = engineWith([
        for (final name in ["collection", "wishlist"])
          _SlowAdapter(
            name,
            () => wishlist.addToWishlist(issueId: 8, seriesId: 5),
          ),
      ]);
      await engine.requestSync(reason: "manual");
      expect(requests, hasLength(1));
    });
  });

  group("identifies the right entity", () {
    test("a read is sent with its issue ID and full timestamp", () async {
      await seedSyncedItem();
      await collection.scrobble(
        issueId: 7,
        dateRead: DateTime.utc(2026, 10, 26, 18, 30),
        rating: 4,
      );
      final result = await drain();

      expect(result.completedCount, 1);
      expect(requests.single.path, "collection/scrobble/");
      expect(requests.single.data, {
        "issue_id": 7,
        "date_read": "2026-10-26T18:30:00.000Z",
        "rating": 4,
      });
      expect((await libraryItem())!.syncStatus, "synced");
    });

    test("a wishlist add is sent and adopts the server ID", () async {
      await wishlist.addToWishlist(issueId: 7, seriesId: 5);
      await drain();

      expect((requests.single.data! as Map)["issue_id"], 7);
      final item = await db.wishlistDao.getByIssueId(7);
      expect(item!.id, 800);
      expect(item.syncStatus, "synced");
    });

    test("subscribe and unsubscribe use the series ID", () async {
      await pullList.subscribe(seriesId: 5);
      await drain();

      expect((requests.single.data! as Map).values, [5]);
      var sub = await db.subscriptionDao.getBySeriesId(5);
      expect(sub!.syncStatus, "synced");
      expect(sub.metronPullListId, 700);

      await pullList.unsubscribe(seriesId: 5);
      await drain();
      expect(requests.last.path, "pull_list/series/5/remove/");
      sub = await db.subscriptionDao.getBySeriesId(5);
      expect(sub!.isActive, isFalse);
      expect(sub.syncStatus, "synced");
    });
  });

  group("uses as few requests as possible", () {
    test("rating and reading a synced issue takes one request", () async {
      await seedSyncedItem();
      await collection.addToCollection(
        issueId: 7,
        seriesId: 5,
        isRead: true,
        rating: 4,
      );
      await collection.scrobble(
        issueId: 7,
        dateRead: DateTime.utc(2026, 10, 26),
        rating: 4,
      );
      await drain();

      expect(requests.map((r) => r.path), ["collection/scrobble/"]);
      expect((await libraryItem())!.syncStatus, "synced");
    });

    test("edits Metron cannot store are not sent", () async {
      await seedSyncedItem();
      await collection.addToCollection(
        issueId: 7,
        seriesId: 5,
        quantityOwned: 3,
        notes: "Signed",
      );
      await drain();

      expect(requests, isEmpty);
      final item = await libraryItem();
      expect(item!.quantityOwned, 3);
      expect(item.syncStatus, "synced");
    });

    test("marking read then unread before syncing sends nothing", () async {
      await seedSyncedItem();
      await collection.addToCollection(issueId: 7, seriesId: 5, isRead: true);
      await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
      await collection.addToCollection(issueId: 7, seriesId: 5);
      await drain();

      expect(requests, isEmpty);
      expect((await libraryItem())!.syncStatus, "synced");
    });
  });

  group("ratings", () {
    test("a rating set on a new, unread item is sent after the add", () async {
      await collection.addToCollection(issueId: 7, seriesId: 5, rating: 3);
      await drain();

      expect(requests.map((r) => "${r.method} ${r.path}"), [
        "POST collection/add/",
        "PATCH collection/900/",
      ]);
      expect(requests.last.data, {"rating": 3});
    });

    test("clearing a rating is sent", () async {
      await seedSyncedItem(isRead: true);
      await collection.addToCollection(
        issueId: 7,
        seriesId: 5,
        isRead: true,
        rating: 5,
      );
      await drain();
      await collection.addToCollection(issueId: 7, seriesId: 5, isRead: true);
      await drain();

      expect(requests.map((r) => r.data), [
        {"rating": 5},
        {"rating": null},
      ]);
    });
  });

  group("keeps the local library intact", () {
    test("removing then re-adding before a sync keeps the item", () async {
      await seedSyncedItem();
      await collection.removeFromCollection(issueId: 7);
      await collection.addToCollection(issueId: 7, seriesId: 5);
      await drain();

      expect(requests, isEmpty);
      final item = await libraryItem();
      expect(item, isNotNull);
      expect(item!.deletedAt, isNull);
      expect(item.metronCollectionId, 900);
    });

    test("re-adding while the removal is in flight adds it again", () async {
      await seedSyncedItem();
      await collection.removeFromCollection(issueId: 7);
      onRequest = () async {
        onRequest = null;
        await collection.addToCollection(issueId: 7, seriesId: 5, rating: 2);
      };
      responses["POST collection/add/"] = (201, '{"id": 901}');
      responses["PATCH collection/901/"] = (200, '{"id": 901}');
      await drain();

      final item = await libraryItem();
      expect(item, isNotNull);
      expect(item!.metronCollectionId, 901);
      expect(item.syncStatus, "synced");
    });

    test("an item deleted on Metron is added back when edited", () async {
      await seedSyncedItem();
      responses["PATCH collection/900/"] = (404, '{"detail": "Not found."}');
      responses["POST collection/add/"] = (201, '{"id": 901}');
      responses["PATCH collection/901/"] = (200, '{"id": 901}');
      await collection.addToCollection(issueId: 7, seriesId: 5, rating: 2);
      final result = await drain();

      expect(result.blockedCount, 0);
      expect((await libraryItem())!.metronCollectionId, 901);
    });
  });

  test("a request interrupted by the app closing is sent again", () async {
    await wishlist.addToWishlist(issueId: 7, seriesId: 5);
    // Claimed, then the process died before the result was recorded.
    await db.outboxDao.claimNextReady(accountId: "local-user");

    final result = await drain();

    expect(result.completedCount, 1);
    expect(requests, hasLength(1));
  });

  test("a change queued behind a delete is released", () async {
    final delete = await db.outboxDao.coalesceDelete(
      accountId: "local-user",
      entityType: OutboxEntityType.subscription,
      entityLocalId: "sub-5",
      coalesceKey: "subscription:5",
    );
    await db.outboxDao.claimNextReady(accountId: "local-user");
    await pullList.subscribe(seriesId: 5);
    await db.outboxDao.updateState(delete!.id, state: OutboxState.pending);
    await drain();

    expect(requests.map((r) => r.method), ["DELETE", "POST"]);
  });

  group("when nothing can be sent", () {
    Future<void> queueThree() async {
      for (final id in [5, 6, 8]) {
        await pullList.subscribe(seriesId: id);
      }
    }

    Future<List<OutboxOperation>> stored() =>
        db.select(db.outboxOperations).get();

    test("a refused token stops the queue, and no change is lost", () async {
      await queueThree();
      responses["POST pull_list/series/add/"] = (
        401,
        '{"detail": "Invalid token."}',
      );

      final result = await drain();

      expect(requests, hasLength(1));
      expect(result.blockedCount, 0);
      await drain();
      // Two more tries would get the address banned.
      expect(requests.length, lessThanOrEqualTo(2));
      expect(
        (await stored()).map((operation) => operation.state),
        isNot(contains(OutboxState.blocked)),
      );
    });

    test("changes made offline are sent once there is a connection", () async {
      await queueThree();
      onRequest = () => throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
      await drain();
      expect(requests, hasLength(1));

      onRequest = null;
      requests.clear();
      await db.outboxDao.retryWaitingEntries();
      final result = await drain();

      expect(requests, hasLength(3));
      expect(result.completedCount, 3);
    });
  });

  group("a library Metron does not know", () {
    test("is sent once", () async {
      await db.libraryItemDao.upsert(
        LibraryItemsCompanion.insert(
          id: "lib-7",
          userId: "local-user",
          metronIssueId: 7,
          metronSeriesId: 5,
          ownershipStatus: "owned",
          isRead: false,
          quantityOwned: const Value(2),
          format: "print",
          createdAt: "2026-01-01T00:00:00.000Z",
          updatedAt: "2026-01-01T00:00:00.000Z",
        ),
      );
      await db.wishlistDao.upsert(
        WishlistItemsCompanion.insert(
          id: const Value(-8),
          issueId: 8,
          seriesId: 5,
          seriesName: "Saga",
          issueNumber: "8",
          createdAt: "2026-01-01T00:00:00.000Z",
          updatedAt: "2026-01-01T00:00:00.000Z",
        ),
      );
      responses["POST wish_list/items/add/"] = (
        201,
        '{"id": 800, "issue": {"id": 8}}',
      );

      expect(await queueUnsentLibrary(db), 2);
      expect(await queueUnsentLibrary(db), 0);
      expect((await libraryItem())!.syncStatus, "pending");
      await drain();

      expect(requests.map((request) => request.path), {
        "collection/add/",
        "wish_list/items/add/",
      });
      expect((await libraryItem())!.metronCollectionId, 900);
      expect(await queueUnsentLibrary(db), 0);
    });

    test("sends reads with their date, also of comics not owned", () async {
      await db.libraryItemDao.upsert(
        LibraryItemsCompanion.insert(
          id: "lib-7",
          userId: "local-user",
          metronIssueId: 7,
          metronSeriesId: 5,
          ownershipStatus: "not_owned",
          isRead: true,
          format: "print",
          createdAt: "2026-01-01T00:00:00.000Z",
          updatedAt: "2026-01-01T00:00:00.000Z",
        ),
      );
      await db
          .into(db.libraryReadLogs)
          .insert(
            LibraryReadLogsCompanion.insert(
              id: "log",
              userId: "local-user",
              collectionItemId: "lib-7",
              readAt: "2025-03-04T12:00:00.000Z",
              createdAt: "2025-03-04T12:00:00.000Z",
            ),
          );

      expect(await queueUnsentLibrary(db), 1);
      // A sync before it was sent must not remove it.
      expect(await db.libraryItemDao.reconcileMissingFromScan("scan"), 0);
      await drain();

      expect(requests.single.path, "collection/scrobble/");
      expect(
        (requests.single.data! as Map)["date_read"],
        "2025-03-04T12:00:00.000Z",
      );
      final item = (await libraryItem())!;
      expect(item.isRead, isTrue);
      expect(item.ownershipStatus, "not_owned");
      expect(item.metronCollectionId, 900);
      expect(await queueUnsentLibrary(db), 0);
    });

    test("does not include what came from Metron", () async {
      await seedSyncedItem();
      expect(await queueUnsentLibrary(db), 0);
    });
  });

  test("the engine sends a held change by itself when the wait ends", () async {
    await seedSyncedItem();
    await collection.scrobble(issueId: 7, dateRead: DateTime.utc(2026));
    final sendAt = DateTime.now().toUtc().add(const Duration(seconds: 4));
    await db
        .update(db.outboxOperations)
        .write(OutboxOperationsCompanion(notBefore: Value(sendAt)));

    final engine = SyncEngine(
      leaseDao: db.syncLeaseDao,
      jobDao: db.syncJobDao,
      outboxDao: db.outboxDao,
      outboxExecutor: executor,
      adapters: const [],
    );
    addTearDown(engine.dispose);

    await Future<void>.delayed(const Duration(milliseconds: 2500));
    expect(requests, isEmpty);
    await Future<void>.delayed(const Duration(seconds: 5));
    expect(requests.single.path, "collection/scrobble/");
  });
}
