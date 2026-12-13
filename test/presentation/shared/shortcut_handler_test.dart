import "package:auto_route/auto_route.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/presentation/shared/shortcut_handler.dart";

class _Router extends RootStackRouter {
  static PageInfo _page(String name) =>
      PageInfo(name, builder: (data) => Text(name));

  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: _page(OnboardingRoute.name), path: "/", initial: true),
    AutoRoute(
      page: PageInfo(
        MainRoute.name,
        builder: (data) =>
            const AutoTabsRouter(routes: [HomeRoute(), LibraryRoute()]),
      ),
      path: "/app",
      children: [
        AutoRoute(page: _page(HomeRoute.name), path: "home"),
        AutoRoute(page: _page(LibraryRoute.name), path: "library"),
      ],
    ),
    AutoRoute(page: _page(IssueDetailsRoute.name), path: "/issue/:issueId"),
    AutoRoute(page: _page(StatsRoute.name), path: "/stats"),
  ];
}

void main() {
  late _Router router;
  late ShortcutHandler handler;

  List<String> pages() => [for (final page in router.stack) page.name!];

  Future<void> start(WidgetTester tester) async {
    router = _Router();
    handler = ShortcutHandler(router);
    router.addListener(() {});
    handler.init();
    addTearDown(handler.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router.config()));
    await tester.pumpAndSettle();
  }

  testWidgets("a page opened before the app has started stays", (tester) async {
    await start(tester);
    handler.open("issue/5");
    await tester.pumpAndSettle();
    expect(pages(), [OnboardingRoute.name]);

    // As the start page does when the user has signed in before.
    await router.replaceAll([const MainRoute()]);
    await tester.pumpAndSettle();
    expect(pages(), [MainRoute.name, IssueDetailsRoute.name]);
    expect(router.stack.last.routeData.params.getInt("issueId"), 5);
  });

  testWidgets("a page is not opened twice, but another comic is", (
    tester,
  ) async {
    await start(tester);
    await router.replaceAll([const MainRoute()]);
    for (final page in ["issue/5", "issue/5", "issue/6", "nothing", "stats"]) {
      handler.open(page);
      await tester.pumpAndSettle();
    }
    expect(pages(), [
      MainRoute.name,
      IssueDetailsRoute.name,
      IssueDetailsRoute.name,
      StatsRoute.name,
    ]);

    // A day opens on the stats page that is there already.
    handler.open("stats/2026-12-08");
    await tester.pumpAndSettle();
    expect(pages().where((name) => name == StatsRoute.name), hasLength(1));
    final args = router.stack.last.routeData.route.args! as StatsRouteArgs;
    expect(args.day, DateTime(2026, 12, 8));
  });

  testWidgets("the library opens on its tab", (tester) async {
    await start(tester);
    await router.replaceAll([const MainRoute()]);
    await tester.pumpAndSettle();
    expect(find.text(HomeRoute.name), findsOneWidget);
    handler.open("library");
    await tester.pumpAndSettle();
    expect(find.text(LibraryRoute.name), findsOneWidget);
  });
}
