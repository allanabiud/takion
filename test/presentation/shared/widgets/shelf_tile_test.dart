import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/page_visits.dart";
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
      expect(find.byType(CoverLean), findsOneWidget);
      // A medium tile alone in its row keeps three covers.
      expect(
        find.descendant(
          of: find.byType(CoverLean),
          matching: find.byType(Transform),
        ),
        findsNWidgets(3),
      );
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
    // Three blank cards while the covers of Lists are not known.
    expect(find.byType(CoverFanBlank), findsNWidgets(3));
  });

  testWidgets("a tile that could not load shows a dash, not a skeleton", (
    tester,
  ) async {
    await pump(tester, [
      ShelfEntry(
        icon: Icons.star,
        label: "All releases",
        covers: null,
        hasFailed: true,
        onTap: () {},
      ),
    ]);
    expect(find.text("–"), findsOneWidget);
    expect(find.byType(SkeletonLine), findsNothing);
    expect(find.byType(CoverFanBlank), findsNothing);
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

  group("CoverLean", () {
    Future<List<Size>> sizes(
      WidgetTester tester,
      int count, {
      CoverLeanShape shape = CoverLeanShape.corner,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 180,
              height: 150,
              child: CoverLean.urls(
                urls: List.filled(count, null),
                cardWidth: 50,
                color: Colors.black,
                shape: shape,
              ),
            ),
          ),
        ),
      );
      return [
        for (final element in find.byType(CoverFanBlank).evaluate())
          (element.renderObject! as RenderBox).size,
      ];
    }

    testWidgets("keeps the shape of a stack with one or two covers", (
      tester,
    ) async {
      // Plain cards, which are not comics, stand behind a lone cover.
      expect(await sizes(tester, 1), hasLength(1));
      expect(
        find.descendant(
          of: find.byType(CoverLean),
          matching: find.byType(Transform),
        ),
        findsNWidgets(3),
      );
    });

    testWidgets("shows no more covers than it has room for", (tester) async {
      expect(await sizes(tester, 7), hasLength(3));
      expect(await sizes(tester, 7, shape: CoverLeanShape.row), hasLength(4));
      expect(
        await sizes(tester, 7, shape: CoverLeanShape.smallRow),
        hasLength(3),
      );
    });

    for (final shape in CoverLeanShape.values) {
      testWidgets("keeps out of the half with the text, as ${shape.name}", (
        tester,
      ) async {
        await sizes(tester, 7, shape: shape);
        final tile = tester.getRect(find.byType(CoverLean));
        for (final element in find.byType(CoverFanBlank).evaluate()) {
          final box = element.renderObject! as RenderBox;
          final left = box.localToGlobal(Offset.zero).dx;
          // Within the tilt of a card.
          expect(left, greaterThan(tile.center.dx - 8));
        }
      });
    }
  });

  testWidgets("covers open again each time the page is visited", (
    tester,
  ) async {
    Future<Offset> visit(int count, Duration after) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PageVisits(
            count: count,
            child: Center(
              child: SizedBox(
                width: 180,
                height: 150,
                child: CoverLean.urls(
                  urls: const [null, null, null],
                  cardWidth: 50,
                  color: Colors.black,
                  shape: CoverLeanShape.corner,
                  opens: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(after);
      return tester.getTopLeft(find.byType(CoverFanBlank).first);
    }

    final open = await visit(0, const Duration(seconds: 1));
    // Back at the start of its opening on the next visit.
    expect(await visit(1, Duration.zero), isNot(open));
    expect(await visit(1, const Duration(seconds: 1)), open);
  });
}
