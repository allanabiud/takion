import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter/foundation.dart" show mapEquals;
import "package:flutter/services.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/router/app_router.gr.dart";

/// Opens the pages that the app icon's shortcuts and the home screen widgets
/// ask for with `takion://shortcut/<page>`.
class ShortcutHandler {
  ShortcutHandler(this._router);

  static const _channel = MethodChannel("takion/shortcut");

  final StackRouter _router;

  /// Waits until the app has started. The start page replaces everything that
  /// was opened before that.
  PageRouteInfo? _waiting;

  void init() {
    _router.addListener(_openWaiting);
    _channel.setMethodCallHandler((call) async {
      if (call.method == "navigate") open(call.arguments as String?);
      return null;
    });
  }

  void dispose() => _router.removeListener(_openWaiting);

  Future<void> checkPending() async =>
      open(await _channel.invokeMethod<String>("getPendingRoute"));

  static Future<void> enableShortcuts() async {
    await _channel.invokeMethod("enableShortcuts");
  }

  void open(String? page) {
    final route = page == null ? null : _resolve(page);
    if (route == null) return;
    _waiting = route;
    _openWaiting();
  }

  void _openWaiting() {
    if (_waiting == null) return;
    // Not in the middle of a change to the pages.
    scheduleMicrotask(() {
      final route = _waiting;
      final stack = _router.stack;
      if (route == null ||
          !stack.any((page) => page.routeData.name == MainRoute.name)) {
        return;
      }
      _waiting = null;
      unawaited(_show(route, over: stack.last.routeData));
    });
  }

  Future<void> _show(PageRouteInfo route, {required RouteData over}) async {
    try {
      final isOnSamePage =
          over.name == route.routeName &&
          mapEquals(over.params.rawMap, route.rawPathParams);
      if (route.routeName == MainRoute.name) {
        await _router.navigate(route);
      } else if (!isOnSamePage) {
        await _router.push(route);
      } else if (route is StatsRoute && route.args?.day != null) {
        await _router.replace(route);
      }
    } catch (error) {
      AppLogger.warning("Could not open a shortcut", error: error);
    }
  }

  static PageRouteInfo? _resolve(String page) {
    switch (page.split("/")) {
      case ["issue", final id]:
        final issueId = int.tryParse(id);
        return issueId == null ? null : IssueDetailsRoute(issueId: issueId);
      case ["stats", final day]:
        return StatsRoute(day: DateTime.tryParse(day));
      case ["stats"]:
        return StatsRoute();
      case ["new-releases"]:
        return const WeeklyReleasesRoute();
      case ["my-pulls"]:
        return const MyPullsRoute();
      case ["library"]:
        return const MainRoute(children: [LibraryRoute()]);
    }
    return null;
  }
}
