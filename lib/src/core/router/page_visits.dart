import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";

/// Grows by one each time a page opened over the tabs is closed, so that the
/// tab below can greet the user again.
final mainScreenReturns = ValueNotifier<int>(0);

/// Counts into [mainScreenReturns]. Dialogs and sheets do not count.
class MainScreenReturnObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && previousRoute?.settings.name == MainRoute.name) {
      mainScreenReturns.value++;
    }
  }
}

/// How many times the user has come to the page below: by its tab, or back
/// from a page opened over it. Covers that open when they are first shown
/// open again each time it changes.
class PageVisits extends InheritedWidget {
  const PageVisits({super.key, required this.count, required super.child});

  final int count;

  /// Zero outside the tabs.
  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageVisits>()?.count ?? 0;

  @override
  bool updateShouldNotify(PageVisits oldWidget) => count != oldWidget.count;
}
