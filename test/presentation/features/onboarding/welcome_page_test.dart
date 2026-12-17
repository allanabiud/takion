import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/onboarding/widgets/cover_wall.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/features/onboarding/widgets/welcome_page.dart";

void main() {
  testWidgets("the covers end before the bottom edge, which only the fade "
      "reaches", (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WelcomePage(onNext: () {})),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final wall = tester.getRect(find.byType(CoverWall));
    final covers = tester.getRect(
      find
          .descendant(
            of: find.byType(CoverWall),
            matching: find.byType(ClipRect),
          )
          .last,
    );
    expect(covers.bottom, lessThanOrEqualTo(wall.bottom - 6));
  });

  testWidgets("the icon sits on the bottom of the covers, not above them", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WelcomePage(onNext: () {})),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final wall = tester.getRect(find.byType(CoverWall));
    final icon = tester.getRect(find.byType(OnboardingAppIcon));
    final title = tester.getRect(find.textContaining("Welcome to"));

    // Within the covers, so it takes no room of its own below them.
    expect(icon.top, lessThan(wall.bottom));
    expect(icon.bottom, lessThanOrEqualTo(title.top));
    expect(icon.left, closeTo(title.left, 1));
  });
}
