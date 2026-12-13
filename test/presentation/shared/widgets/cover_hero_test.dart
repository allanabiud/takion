import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/cover_hero.dart";

void main() {
  Widget cover(BuildContext context, String name) => CoverHero(
    tag: "issue-cover-1",
    imageUrl: "https://example.com/a.jpg",
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: Center(
            child: Hero(
              tag: "issue-cover-1",
              child: SizedBox.square(key: ValueKey("page"), dimension: 300),
            ),
          ),
        ),
      ),
    ),
    builder: (context, hero, onTap) => GestureDetector(
      onTap: onTap,
      child: hero(
        SizedBox.square(
          dimension: 60,
          child: ColoredBox(color: Colors.red, child: Text(name)),
        ),
      ),
    ),
  );

  Future<void> pump(WidgetTester tester, {bool still = false}) =>
      tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [cover(context, "first"), cover(context, "second")],
              ),
            ),
          ),
        ),
      );

  Finder travelling() =>
      find.byWidgetPredicate((widget) => widget is HeroMode && widget.enabled);

  testWidgets("the tapped cover travels, also when it is on the page twice", (
    tester,
  ) async {
    await pump(tester);
    expect(travelling(), findsNothing);

    for (final name in ["first", "second"]) {
      await tester.tap(find.text(name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      // In flight, drawn above both pages.
      expect(find.text(name), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey("page")), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(travelling(), findsOneWidget);
    }
  });

  testWidgets("does not travel when less movement is asked for", (
    tester,
  ) async {
    await pump(tester, still: true);
    await tester.tap(find.text("first"));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(travelling(), findsNothing);
  });
}
