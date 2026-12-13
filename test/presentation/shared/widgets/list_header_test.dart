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

  testWidgets("status icons line up under names of any length", (tester) async {
    Widget caption(String key, String name) => SizedBox(
      width: 120,
      child: CoverCaption(
        label: "#1",
        name: name,
        status: SizedBox.square(key: ValueKey(key), dimension: 22),
      ),
    );
    await pump(
      tester,
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption("short", "Saga"),
          caption("long", "The Amazing Adventures of Everyone"),
        ],
      ),
      scale: 1.3,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey("short"))).dy,
      tester.getTopLeft(find.byKey(const ValueKey("long"))).dy,
    );
    // Nothing is reserved for a second line.
    expect(
      tester.getSize(find.byType(CoverCaption).first).height,
      lessThan(tester.getSize(find.byType(CoverCaption).last).height),
    );
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets("a card is as tall as it says at text size $scale", (
      tester,
    ) async {
      const name = "The Amazing Adventures of Everyone";
      late double said;
      await pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: Builder(
            builder: (context) {
              said = CoverCaption.heightFor(
                context,
                names: const ["Saga", name],
                width: 120,
              );
              return const SizedBox(
                width: 120,
                child: CoverCaption(label: "#1", name: name),
              );
            },
          ),
        ),
        scale: scale,
      );
      expect(
        tester.getSize(find.byType(CoverCaption)).height,
        closeTo(said, 1),
      );
    });
  }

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
