import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double scale = 1,
    Size size = const Size(360, 800),
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets("a line is as tall as its text at $scale", (tester) async {
      const style = TextStyle(fontSize: 22, height: 1.25);
      await pump(
        tester,
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonLine(key: ValueKey("gap"), width: 80, style: style),
            Text("Saga", key: ValueKey("text"), style: style),
          ],
        ),
        scale: scale,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey("gap"))).height,
        tester.getSize(find.byKey(const ValueKey("text"))).height,
      );
    });

    testWidgets("rows of every kind fit at $scale", (tester) async {
      for (final image in RowSkeletonImage.values) {
        await pump(tester, RowsSkeleton(image: image), scale: scale);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets("a card keeps its size while it loads at $scale", (
      tester,
    ) async {
      await pump(
        tester,
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IssueCardSkeleton(key: ValueKey("gap"), hasName: false),
            CoverCard(
              key: ValueKey("card"),
              width: 132,
              cover: AspectRatio(aspectRatio: 2 / 3),
              caption: CoverCaption(label: "#4", name: null),
            ),
          ],
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey("gap"))).height,
        tester.getSize(find.byKey(const ValueKey("card"))).height,
      );
    });
  }

  testWidgets("text fades into the place of its gap", (tester) async {
    Widget line(String? text) => Align(
      alignment: Alignment.topLeft,
      child: FillInText(
        text,
        key: const ValueKey("line"),
        placeholderWidth: 120,
        style: const TextStyle(fontSize: 16),
      ),
    );
    await pump(tester, line(null));
    final before = tester.getSize(find.byKey(const ValueKey("line"))).height;
    expect(find.byType(SkeletonLine), findsOneWidget);
    await pump(tester, line("Saga"));
    expect(find.text("Saga"), findsOneWidget);
    expect(find.byType(SkeletonLine), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey("line"))).height, before);
  });

  testWidgets("a tile keeps its height when its number arrives", (
    tester,
  ) async {
    Widget tile(int? count) => Builder(
      builder: (context) => TileGroup(
        rows: [
          [
            (corners) => ShelfTile(
              key: const ValueKey("tile"),
              corners: corners,
              entry: ShelfEntry(
                icon: Icons.star,
                label: "Wishlist",
                count: count,
                covers: null,
                onTap: () {},
              ),
            ),
          ],
        ],
      ),
    );
    await pump(tester, tile(null));
    final loading = tester.getSize(find.byKey(const ValueKey("tile")));
    expect(find.byType(SkeletonLine), findsOneWidget);
    await pump(tester, tile(19));
    expect(tester.getSize(find.byKey(const ValueKey("tile"))), loading);
    expect(find.byType(SkeletonLine), findsNothing);
  });

  testWidgets("a details header keeps its place while it loads", (
    tester,
  ) async {
    await pump(
      tester,
      const Column(
        children: [
          DetailSheetHeader.loading(key: ValueKey("gap")),
          DetailSheetHeader(
            key: ValueKey("header"),
            title: "Saga",
            meta: [DetailMetaText("Image")],
            favorite: SizedBox.square(dimension: 44),
          ),
        ],
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey("gap"))).height,
      tester.getSize(find.byKey(const ValueKey("header"))).height,
    );
  });
}
