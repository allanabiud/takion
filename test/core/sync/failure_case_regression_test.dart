import "package:drift/drift.dart" hide isNull, isNotNull;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/cache/cache_mode.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/network/conditional_interceptor.dart";
import "package:takion/src/core/network/remote_page.dart";
import "package:takion/src/data/collection/datasources/remote/metron_collection_remote_data_source.dart";
import "package:takion/src/data/common/drift/daos/outbox_dao.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/pull_list/datasources/remote/metron_pull_list_remote_data_source.dart";
import "package:takion/src/data/wishlist/datasources/remote/metron_wishlist_remote_data_source.dart";
import "package:takion/src/domain/collection/repositories/collection_repository.dart";
import "package:takion/src/domain/pull_list/repositories/pull_list_repository.dart";
import "package:dio/dio.dart";

class MockCollectionRepository extends Mock implements CollectionRepository {}

class MockPullListRepository extends Mock implements MetronPullListRepository {}

class MockCollectionRemoteDataSource extends Mock
    implements MetronCollectionRemoteDataSource {}

class MockPullListRemoteDataSource extends Mock
    implements MetronPullListRemoteDataSource {}

class MockWishlistRemoteDataSource extends Mock
    implements MetronWishlistRemoteDataSource {}

class CapturingRequestHandler extends RequestInterceptorHandler {
  RequestOptions? captured;

  @override
  void next(RequestOptions requestOptions) {
    captured = requestOptions;
  }
}

class CapturingResponseHandler extends ResponseInterceptorHandler {
  Response? captured;

  @override
  void next(Response response) {
    captured = response;
  }

  @override
  void resolve(Response response) {
    captured = response;
  }
}

RemotePage<T> buildPage<T>(List<T> items, {Uri? next}) => RemotePage<T>(
  items: items,
  count: items.length,
  next: next,
  previous: null,
  fetchedAt: DateTime.now().toUtc(),
);

void main() {
  group("Core Failure Cases & Safety Rail Regression Tests", () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    // -------------------------------------------------------------------------
    // 2. 304 list decoding
    // -------------------------------------------------------------------------
    test(
      "Failure Case 2: 304 response restores cached body so JSON decoders never encounter empty body",
      () async {
        const cacheKey = "/api/collection/";
        const cachedJson = '{"count": 1, "results": [{"id": 42}]}';

        await db.remoteCacheDao.upsertEntry(
          accountId: "default",
          cacheKey: cacheKey,
          etag: '"etag-123"',
          payloadJson: cachedJson,
          fetchedAt: DateTime.now().toUtc(),
          staleAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );

        final interceptor = ConditionalRequestInterceptor(
          db,
          defaultAccountId: "default",
        );
        final requestOptions = RequestOptions(
          method: "GET",
          path: "https://metron.cloud$cacheKey",
          extra: const CacheRequestOptions(
            cacheKey: cacheKey,
            accountId: "default",
          ).toExtra(),
        );

        final reqHandler = CapturingRequestHandler();
        await interceptor.onRequest(requestOptions, reqHandler);

        // Simulate 304 Not Modified response with empty body from server
        final response304 = Response<dynamic>(
          requestOptions: reqHandler.captured ?? requestOptions,
          statusCode: 304,
          data: "",
          headers: Headers.fromMap({
            "etag": ['"etag-123"'],
          }),
        );

        final handler = CapturingResponseHandler();
        await interceptor.onResponse(response304, handler);

        expect(handler.captured, isNotNull);
        // Body was transparently restored from cached entry rather than returning empty ""
        expect(handler.captured!.data, isA<Map<String, dynamic>>());
        expect((handler.captured!.data as Map)["count"], 1);
      },
    );

    // -------------------------------------------------------------------------
    // 5. Create -> Edit identity dependency
    // -------------------------------------------------------------------------
    test(
      "Failure Case 5: Dependent edit operation waits for create operation and inherits remote ID",
      () async {
        final outboxDao = OutboxDao(db);

        // 1. Enqueue create operation
        const createOpId = "op-create-1";
        const editOpId = "op-edit-2";
        const localIssueId = "local-uuid-42";

        await outboxDao.upsert(
          OutboxOperationsCompanion(
            id: const Value(createOpId),
            accountId: const Value("default"),
            entityType: const Value("collection"),
            entityLocalId: const Value(localIssueId),
            operation: const Value(OutboxOperationType.create),
            payloadJson: const Value('{"issue_id": 5001}'),
            coalesceKey: const Value("collection:$localIssueId"),
            state: const Value(OutboxState.pending),
            createdAt: Value(DateTime.utc(2026, 1, 1, 10, 0)),
            updatedAt: Value(DateTime.utc(2026, 1, 1, 10, 0)),
          ),
        );

        // 2. Enqueue edit operation depending on create operation
        await outboxDao.upsert(
          OutboxOperationsCompanion(
            id: const Value(editOpId),
            accountId: const Value("default"),
            entityType: const Value("collection"),
            entityLocalId: const Value(localIssueId),
            operation: const Value(OutboxOperationType.patch),
            payloadJson: const Value('{"is_read": true}'),
            coalesceKey: const Value("collection:$localIssueId"),
            dependsOnId: const Value(createOpId), // Dependent!
            state: const Value(OutboxState.pending),
            createdAt: Value(DateTime.utc(2026, 1, 1, 10, 1)),
            updatedAt: Value(DateTime.utc(2026, 1, 1, 10, 1)),
          ),
        );

        // Before create completes, edit is blocked and cannot be dispatched independently
        final readyBefore = await outboxDao.getReady(accountId: "default");
        expect(readyBefore.map((e) => e.id), contains(createOpId));
        expect(readyBefore.map((e) => e.id), isNot(contains(editOpId)));

        // When create completes and releases dependents with remote ID 999:
        await outboxDao.releaseDependents(createOpId, 999);
        final readyAfter = await outboxDao.getReady(accountId: "default");
        expect(readyAfter.map((e) => e.id), contains(editOpId));
        final unblockedEdit = await outboxDao.getById(editOpId);
        expect(unblockedEdit?.entityRemoteId, 999);
      },
    );
  });
}
