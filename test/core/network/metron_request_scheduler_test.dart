import "package:clock/clock.dart";
import "package:dio/dio.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/network/metron_request_scheduler.dart";
import "package:takion/src/core/network/request_priority.dart";

class _Tracked {
  _Tracked(Future<RequestDispatch> future, this.path, this.onSent) {
    future.then((d) {
      result = d;
      done = true;
      if (d == RequestDispatch.sent) onSent(path);
    });
  }

  final String path;
  final void Function(String path) onSent;

  RequestDispatch? result;
  bool done = false;

  bool get sent => done && result == RequestDispatch.sent;
  bool get dropped => done && result == RequestDispatch.dropped;
}

void main() {
  late MetronRequestScheduler scheduler;
  final dispatchOrder = <String>[];

  setUp(dispatchOrder.clear);

  _Tracked enqueue(RequestPriority priority, {String path = "/x/"}) {
    return _Tracked(
      scheduler.enqueue(
        request: RequestOptions(path: path),
        priority: priority,
      ),
      path,
      dispatchOrder.add,
    );
  }

  void completeRequest() {
    scheduler.requestCompleted();
  }

  group("MetronRequestScheduler", () {
    test("P0 dispatches before queued P2/P3 (preemption)", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 18,
          maxConcurrent: 1,
        );

        final p3 = enqueue(RequestPriority.drop, path: "/p3");
        final p2 = enqueue(RequestPriority.background, path: "/p2");
        final p0 = enqueue(RequestPriority.high, path: "/p0");

        async.flushMicrotasks();
        expect(p3.sent, isTrue);
        expect(p2.done, isFalse);
        expect(p0.done, isFalse);

        completeRequest();
        async.flushMicrotasks();
        expect(p0.sent, isTrue);
        expect(p2.done, isFalse);

        completeRequest();
        async.flushMicrotasks();
        expect(p2.sent, isTrue);
        expect(dispatchOrder, ["/p3", "/p0", "/p2"]);
      });
    });

    test("FIFO within a priority class", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 18,
          maxConcurrent: 1,
        );

        final a = enqueue(RequestPriority.normal, path: "/a");
        final b = enqueue(RequestPriority.normal, path: "/b");
        final c = enqueue(RequestPriority.normal, path: "/c");

        async.flushMicrotasks();
        expect(a.sent, isTrue);

        completeRequest();
        async.flushMicrotasks();
        expect(b.sent, isTrue);

        completeRequest();
        async.flushMicrotasks();
        expect(c.sent, isTrue);
        expect(dispatchOrder, ["/a", "/b", "/c"]);
      });
    });

    test("background work leaves part of each minute for the user", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          reservedForeground: 1,
          // This test isolates the per-minute burst reservation; the
          // concurrency cap is covered by concurrency_reservation_test.
          maxConcurrent: 30,
        );

        final background = [
          for (var i = 0; i < 13; i++)
            enqueue(RequestPriority.background, path: "/bg$i"),
        ];
        async.flushMicrotasks();
        // 12 of Metron's 20 a minute, leaving 8 for what the user opens.
        expect(background.where((request) => request.sent).length, 12);
        expect(background.last.done, isFalse);

        final opened = [
          for (var i = 0; i < 8; i++)
            enqueue(RequestPriority.normal, path: "/fg$i"),
        ];
        async.flushMicrotasks();
        expect(opened.every((request) => request.sent), isTrue);

        async.elapse(const Duration(minutes: 1, seconds: 1));
        expect(background.last.sent, isTrue);
      });
    });

    test("says until when a page waits for the limit, not for background", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(maxConcurrent: 30);
        for (var i = 0; i < 13; i++) {
          enqueue(RequestPriority.background, path: "/bg$i");
        }
        async.flushMicrotasks();
        // Background waiting its turn is nothing the user waits for.
        expect(scheduler.openedWaitUntil.value, isNull);

        for (var i = 0; i < 9; i++) {
          enqueue(RequestPriority.normal, path: "/fg$i");
        }
        async.flushMicrotasks();
        final until = scheduler.openedWaitUntil.value;
        expect(until, isNotNull);
        expect(
          until!.difference(clock.now()).inSeconds,
          inInclusiveRange(55, 60),
        );

        async.elapse(const Duration(minutes: 1, seconds: 1));
        expect(scheduler.openedWaitUntil.value, isNull);
      });
    });

    test("foreground shares the hard per-minute cap", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 2,
          reservedForeground: 1,
        );

        final fg1 = enqueue(RequestPriority.normal, path: "/fg1");
        final fg2 = enqueue(RequestPriority.normal, path: "/fg2");
        final fg3 = enqueue(RequestPriority.normal, path: "/fg3");

        async.flushMicrotasks();
        expect(fg1.sent, isTrue);
        expect(fg2.sent, isTrue);
        expect(fg3.done, isFalse);

        async.elapse(const Duration(minutes: 1, seconds: 1));
        expect(fg3.sent, isTrue);
      });
    });

    test("P3 request is dropped after backgroundMaxWait", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 1,
          reservedForeground: 0,
          maxConcurrent: 8,
          backgroundMaxWait: const Duration(seconds: 30),
        );

        final blocker = enqueue(RequestPriority.normal, path: "/blocker");
        async.flushMicrotasks();
        expect(blocker.sent, isTrue);

        final p3 = enqueue(RequestPriority.drop, path: "/p3");
        async.flushMicrotasks();
        expect(p3.done, isFalse);

        async.elapse(const Duration(seconds: 31));
        expect(p3.dropped, isTrue);
      });
    });

    test("P2 request is promoted to foreground instead of being dropped", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 1,
          reservedForeground: 0,
          maxConcurrent: 8,
          backgroundMaxWait: const Duration(seconds: 30),
        );

        final blocker = enqueue(RequestPriority.normal, path: "/blocker");
        async.flushMicrotasks();
        expect(blocker.sent, isTrue);

        final p2 = enqueue(RequestPriority.background, path: "/p2");
        async.flushMicrotasks();
        expect(p2.done, isFalse);

        async.elapse(const Duration(minutes: 1, seconds: 1));
        expect(p2.sent, isTrue);
        expect(dispatchOrder, ["/blocker", "/p2"]);
      });
    });

    test("sustained budget exhaustion delays dispatch until reset", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 18,
          maxConcurrent: 8,
        );

        final resetSeconds = clock.now().millisecondsSinceEpoch ~/ 1000 + 60;
        scheduler.onResponse({
          "x-ratelimit-sustained-remaining": ["0"],
          "x-ratelimit-sustained-reset": ["$resetSeconds"],
        });

        final req = enqueue(RequestPriority.normal, path: "/req");
        async.flushMicrotasks();
        expect(req.done, isFalse);

        async.elapse(const Duration(seconds: 61));
        expect(req.sent, isTrue);
      });
    });

    test("burst limit updates from x-ratelimit-burst-limit header", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 20,
          maxConcurrent: 8,
        );

        expect(scheduler.burstLimit, 20);

        scheduler.onResponse({
          "x-ratelimit-burst-limit": ["45"],
          "x-ratelimit-burst-remaining": ["44"],
        });

        expect(scheduler.burstLimit, 45);
        expect(scheduler.state.burstLimit, 45);
        expect(scheduler.state.burstRemaining, 44);
      });
    });

    test("what is left does not change the known limit", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 20,
          maxConcurrent: 8,
        );

        scheduler.onResponse({
          "x-ratelimit-burst-limit": ["50"],
        });
        expect(scheduler.burstLimit, 50);

        scheduler.onResponse({
          "x-ratelimit-burst-remaining": ["42"],
        });
        expect(scheduler.burstLimit, 50);
      });
    });

    test("dispatches up to dynamic burst limit instead of hardcoded default", () {
      fakeAsync((async) {
        scheduler = MetronRequestScheduler(
          maxRequestsPerMinute: 20,
          maxConcurrent: 8,
        );

        scheduler.onResponse({
          "x-ratelimit-burst-limit": ["45"],
          "x-ratelimit-burst-remaining": ["44"],
        });

        // Enqueue 25 requests - all should dispatch without hitting the old 20 cap
        final requests = <_Tracked>[];
        for (var i = 0; i < 25; i++) {
          requests.add(enqueue(RequestPriority.normal, path: "/$i"));
        }

        // Drain: complete active requests so queued ones can dispatch
        for (var i = 0; i < 25; i++) {
          async.flushMicrotasks();
          completeRequest();
        }
        async.flushMicrotasks();

        for (final r in requests) {
          expect(r.sent, isTrue);
        }
      });
    });
  });
}
