import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/status_indicator_icons.dart";

void main() {
  Future<void> pump(
    WidgetTester tester, {
    bool pulled = false,
    bool collected = false,
    bool read = false,
    bool wishlisted = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: StatusIndicatorIcons(
            isPulled: pulled,
            isCollected: collected,
            isRead: read,
            isWishlisted: wishlisted,
          ),
        ),
      ),
    ),
  );

  testWidgets("only shows statuses that are on, in a fixed order", (
    tester,
  ) async {
    await pump(tester, pulled: true, collected: true, read: true);

    final icons = tester.widgetList<Icon>(find.byType(Icon)).map((i) => i.icon);
    expect(icons, [
      Icons.shopping_bag,
      Icons.inventory_2,
      Icons.bookmark_added,
    ]);
    expect(find.bySemanticsLabel("Wishlisted"), findsNothing);
    expect(find.bySemanticsLabel("Read"), findsOneWidget);
  });

  testWidgets("keeps its height when a status comes and goes", (tester) async {
    await pump(tester);
    final height = tester.getSize(find.byType(StatusIndicatorIcons)).height;

    await pump(tester, collected: true);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byIcon(Icons.inventory_2), findsOneWidget);
    expect(tester.getSize(find.byType(StatusIndicatorIcons)).height, height);
    await tester.pumpAndSettle();

    await pump(tester);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byIcon(Icons.inventory_2), findsOneWidget, reason: "leaving");
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.inventory_2), findsNothing);
    expect(tester.getSize(find.byType(StatusIndicatorIcons)).height, height);
  });
}
