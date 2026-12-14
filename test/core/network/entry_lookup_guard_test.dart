import "dart:async";

import "package:clock/clock.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/network/metron_dio_factory.dart";
import "package:takion/src/core/network/rate_limit_interceptor.dart";

import "../../helpers/fake_metron_http_adapter.dart";

RequestOptions _get(String path, {String method = "GET"}) => RequestOptions(
  method: method,
  baseUrl: "https://metron.cloud/api/",
  path: path,
);

/// How many of [count] requests in a row got through.
int _countAllowed(
  EntryLookupGuard guard,
  int count, {
  required bool isAutomatic,
}) {
  for (var i = 0; i < count; i++) {
    try {
      guard.record(isAutomatic: isAutomatic);
    } on EntryLookupLimitException {
      return i;
    }
  }
  return count;
}

void main() {
  test("only counts requests for numbered entries", () {
    for (final path in [
      "issue/12/",
      "series/7/issue_list/?page=2",
      "reading_list/3/items/",
      "https://metron.cloud/api/character/9/",
    ]) {
      expect(EntryLookupGuard.isEntryLookup(_get(path)), isTrue, reason: path);
    }
    for (final path in [
      "issue/",
      "issue/?series_id=7",
      "collection/44/",
      "pull_list/issues/",
      "wish_list/items/",
    ]) {
      expect(EntryLookupGuard.isEntryLookup(_get(path)), isFalse, reason: path);
    }
    expect(
      EntryLookupGuard.isEntryLookup(_get("issue/12/", method: "PATCH")),
      isFalse,
    );
  });

  test("lets few automatic lookups through in ten minutes", () {
    var now = DateTime.utc(2026);
    withClock(Clock(() => now), () {
      final guard = EntryLookupGuard();
      expect(
        _countAllowed(guard, 50, isAutomatic: true),
        EntryLookupGuard.maxAutomatic,
      );
      // The user can still open pages.
      expect(_countAllowed(guard, 5, isAutomatic: false), 5);

      now = now.add(EntryLookupGuard.window + const Duration(seconds: 1));
      expect(
        _countAllowed(guard, 50, isAutomatic: true),
        EntryLookupGuard.maxAutomatic,
      );
    });
  });

  test("limits automatic lookups in a day", () {
    var now = DateTime.utc(2026);
    withClock(Clock(() => now), () {
      final guard = EntryLookupGuard();
      var allowed = 0;
      for (var i = 0; i < 100; i++) {
        allowed += _countAllowed(guard, 50, isAutomatic: true);
        now = now.add(const Duration(minutes: 11));
      }
      expect(allowed, EntryLookupGuard.maxAutomaticPerDay);
    });
  });

  test("a restart does not start the count again", () {
    final first = EntryLookupGuard();
    _countAllowed(first, 50, isAutomatic: true);

    final restored = EntryLookupGuard()..restore(first.toJson());

    expect(_countAllowed(restored, 5, isAutomatic: true), 0);
  });

  group("the Metron client", () {
    late FakeMetronHttpAdapter server;
    late Dio dio;
    late RateLimitInterceptor limiter;
    String? token;
    var isSignedOut = false;

    void answer(int statusCode, Map<String, Object> json) => server.onPath(
      "",
      (_) => FakeMetronHttpAdapter.jsonResponseBody(statusCode, json),
    );

    setUp(() {
      server = FakeMetronHttpAdapter();
      token = "secret";
      isSignedOut = false;
      limiter = RateLimitInterceptor(maxRequestsPerMinute: 1000);
      dio = buildMetronDio(
        readToken: () async => token,
        rateLimitInterceptor: limiter,
        onAuthFailure: () {
          token = null;
          isSignedOut = true;
        },
      )..httpClientAdapter = server;
    });
    tearDown(() => limiter.dispose());

    test("refuses to walk through entries in the background", () async {
      answer(200, {"id": 1});
      final errors = <Object>[];
      await runZoned(() async {
        for (var id = 1; id <= 30; id++) {
          try {
            await dio.get<dynamic>("series/$id/");
          } catch (error) {
            errors.add(error);
          }
        }
      }, zoneValues: {backgroundZoneKey: true});

      expect(server.recordedRequests, hasLength(EntryLookupGuard.maxAutomatic));
      expect(EntryLookupLimitException.of(errors.first), isNotNull);
      // A refused request must not keep others waiting.
      await dio.get<dynamic>("issue/");
      expect(limiter.scheduler.activeRequestCount, 0);
    });

    test("only asks for the page that is still open", () async {
      answer(200, {"id": 1});
      var openId = 0;
      final requests = <Future<void>>[];
      for (var id = 1; id <= 10; id++) {
        openId = id;
        requests.add(
          runZoned(
            () => dio
                .get<dynamic>("issue/$id/")
                .then<void>((_) {}, onError: (_) {}),
            zoneValues: {isWantedZoneKey: () => openId == id},
          ),
        );
      }
      await Future.wait(requests);

      expect(server.recordedRequests.single.uri.path, "/api/issue/10/");
    });

    test("says which app it is", () async {
      answer(200, {"id": 1});
      await dio.get<dynamic>("issue/");
      expect(
        server.recordedRequests.single.headers["User-Agent"],
        startsWith("Takion"),
      );
    });

    test("sends nothing without a token", () async {
      token = null;
      await expectLater(
        dio.get<dynamic>("issue/"),
        throwsA(isA<DioException>()),
      );
      expect(server.recordedRequests, isEmpty);
    });

    test("tries a refused token only once", () async {
      answer(401, {"detail": "Invalid token."});
      final answers = await Future.wait([
        for (var page = 1; page <= 8; page++)
          dio
              .get<dynamic>("issue/", queryParameters: {"page": page})
              .then((_) => true, onError: (_) => false),
      ]);

      expect(answers, everyElement(isFalse));
      expect(server.recordedRequests, hasLength(1));
      expect(isSignedOut, isTrue);
    });

    test("a request cancelled while it waits takes no place", () async {
      answer(200, {"id": 1});
      limiter.noteRetryAfter(const Duration(seconds: 1));
      final cancelToken = CancelToken();
      final waiting = dio
          .get<dynamic>("issue/", cancelToken: cancelToken)
          .then((_) => true, onError: (_) => false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      cancelToken.cancel();

      expect(await waiting, isFalse);
      await dio.get<dynamic>("series/");
      expect(server.recordedRequests.single.uri.path, "/api/series/");
      expect(limiter.scheduler.activeRequestCount, 0);
    });
  });
}
