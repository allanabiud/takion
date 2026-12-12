import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double textScale = 1}) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  testWidgets("the header keeps its order around a long title", (tester) async {
    var opened = false;
    var toggled = false;
    await pump(
      tester,
      textScale: 1.5,
      DetailSheetHeader(
        title: "The Amazing Adventures of the Teenage Mutant Ninja Turtles #12",
        meta: [
          DetailLink(
            label: "The Amazing Adventures of the Teenage Mutant Ninja Turtles",
            onTap: () => opened = true,
            trailing: const Icon(Icons.notifications_active, size: 16),
          ),
          const DetailMetaText("Sep 9, 2026"),
        ],
        favorite: FavoriteToggleButton(
          isFavorite: false,
          onToggleFavorite: () => toggled = true,
        ),
        actions: DetailActionRow(
          primary: FilledButton(onPressed: () {}, child: const Text("Main")),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.textContaining("#12"));
    final link = tester.getRect(find.byType(DetailLink));
    final date = tester.getRect(find.text("Sep 9, 2026"));
    final favorite = tester.getRect(find.byType(FavoriteToggleButton));
    final action = tester.getRect(find.byType(DetailActionRow));

    expect(link.top, greaterThanOrEqualTo(title.bottom));
    expect(date.top, greaterThanOrEqualTo(link.bottom));
    expect(action.top, greaterThan(date.bottom));
    // The button sits at the top right and never over the text.
    expect(favorite.top, title.top);
    expect(favorite.right, 320 - DetailLayout.margin);
    expect(title.right, lessThan(favorite.left));
    expect(link.right, lessThan(favorite.left));

    await tester.tap(find.byType(DetailLink));
    await tester.tap(find.byType(FavoriteToggleButton));
    expect((opened, toggled), (true, true));
  });

  testWidgets("cards get room for larger text", (tester) async {
    await pump(
      tester,
      textScale: 1.5,
      DetailCardStrip(
        title: "Creators",
        height: 126,
        itemCount: 1,
        itemBuilder: (_, _) => const Column(
          children: [
            SizedBox(height: 94),
            SizedBox(
              width: 60,
              child: Text(
                "Two long words",
                maxLines: 2,
                style: TextStyle(fontSize: 12, height: 4 / 3),
              ),
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets("a folded summary shows whole lines at any text size", (
    tester,
  ) async {
    await pump(
      tester,
      textScale: 1.5,
      ExpandableDescription(description: "word " * 200),
    );

    final text = find.textContaining("word");
    final shown = tester.getSize(
      find.ancestor(of: text, matching: find.byType(ClipRect)).first,
    );
    final style = Theme.of(tester.element(text)).textTheme.bodyMedium;
    final fourLines = TextPainter(
      text: TextSpan(text: "word " * 200, style: style),
      maxLines: 4,
      textDirection: TextDirection.ltr,
      textScaler: const TextScaler.linear(1.5),
    )..layout(maxWidth: 320);
    expect(shown.height, closeTo(fourLines.height, 0.5));
  });
}
