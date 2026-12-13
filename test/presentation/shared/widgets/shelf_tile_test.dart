import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  ShelfEntry entry(String label, List<String>? covers) => ShelfEntry(
    icon: Icons.star,
    label: label,
    count: covers?.length,
    covers: covers,
    onTap: () {},
  );

  Future<void> pump(
    WidgetTester tester,
    List<ShelfEntry> entries, {
    double scale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Builder(
              builder: (context) =>
                  TileGroup(rows: ShelfTile.arrange(context, entries)),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Rect tile(WidgetTester tester, String label) =>
      tester.getRect(find.byKey(ValueKey(label)));

  for (final scale in [1.0, 2.0]) {
    testWidgets("tiles without covers are low and come last at $scale", (
      tester,
    ) async {
      await pump(tester, [
        entry("Wishlist", const []),
        entry("Unrated", const ["", "", ""]),
        entry("Favorites", const []),
      ], scale: scale);
      expect(tester.takeException(), isNull);
      final (full, plain) = (tile(tester, "Unrated"), tile(tester, "Wishlist"));
      // The only one with covers has the row to itself.
      expect(full.width, 360 - 32);
      expect(full.bottom, lessThan(plain.top));
      expect(plain.height, lessThan(full.height));
      expect(find.byType(CoverFan), findsOneWidget);
    });
  }

  testWidgets("two tiles with covers share a row, also while loading", (
    tester,
  ) async {
    await pump(tester, [
      entry("Lists", null),
      entry("Unrated", const [""]),
    ]);
    expect(tile(tester, "Lists").top, tile(tester, "Unrated").top);
    expect(find.byType(CoverFanBlank), findsNWidgets(3));
  });

  testWidgets("a fan has room for all of its turned covers", (tester) async {
    for (final count in [1, 2, 3, 5]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: CoverFan(
              key: const ValueKey("fan"),
              cardWidth: 50,
              cards: [
                for (var i = 0; i < count; i++)
                  SizedBox.expand(key: ValueKey(i)),
              ],
            ),
          ),
        ),
      );
      final fan = tester
          .getRect(find.byKey(const ValueKey("fan")))
          .inflate(0.01);
      for (var i = 0; i < count; i++) {
        final box = tester.renderObject<RenderBox>(find.byKey(ValueKey(i)));
        for (final corner in [
          Offset.zero,
          Offset(box.size.width, 0),
          Offset(0, box.size.height),
          box.size.bottomRight(Offset.zero),
        ]) {
          expect(fan.contains(box.localToGlobal(corner)), isTrue);
        }
      }
    }
  });
}
