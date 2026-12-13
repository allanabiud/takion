import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets("the sort button is at the far end at scale $scale", (
      tester,
    ) async {
      await pump(
        tester,
        ListHeader(
          count: 8,
          unit: "comic",
          sortLabel: "A to Z",
          onSortTap: () {},
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getTopRight(find.byType(FilledButton)).dx, 360 - 16);
      expect(tester.getTopLeft(find.text("8 comics")).dx, 16);
    });
  }

  testWidgets("names of one and two lines take the same height", (
    tester,
  ) async {
    await pump(
      tester,
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: TwoLineTitle("Saga #1")),
          SizedBox(
            width: 120,
            child: TwoLineTitle("The Amazing Adventures of Everyone #1"),
          ),
        ],
      ),
      scale: 1.3,
    );
    final titles = find.byType(TwoLineTitle);
    expect(
      tester.getSize(titles.first).height,
      closeTo(tester.getSize(titles.last).height, 0.5),
    );
  });

  testWidgets("the navigation bar names the open tab", (tester) async {
    var selected = 0;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => FloatingNavBar(
          selectedIndex: selected,
          onSelected: (i) => setState(() => selected = i),
          items: const [
            (icon: Icons.home, selectedIcon: Icons.home, label: "Home"),
            (icon: Icons.book, selectedIcon: Icons.book, label: "Library"),
          ],
        ),
      ),
      scale: 2,
    );
    await tester.tap(find.byIcon(Icons.book));
    await tester.pumpAndSettle();

    expect(selected, 1);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSemantics(find.bySemanticsLabel("Library")),
      isSemantics(isSelected: true, isButton: true),
    );
  });
}
