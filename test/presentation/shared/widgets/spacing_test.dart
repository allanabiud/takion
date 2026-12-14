import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    AppSpacing spacing = AppSpacing.comfortable,
    double scale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [spacing]),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets("compact spacing shrinks gaps and paddings alike", (
    tester,
  ) async {
    const content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VGap(16),
        SpacedPadding(
          padding: EdgeInsets.all(16),
          child: SizedBox(height: 10, width: 10),
        ),
      ],
    );
    await pump(tester, content);
    expect(tester.getSize(find.byType(VGap)).height, 16);
    expect(tester.getSize(find.byType(SpacedPadding)).height, 42);

    await pump(tester, content, spacing: AppSpacing.compact);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(VGap)).height, 12);
    expect(tester.getSize(find.byType(SpacedPadding)).height, 34);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets("a long issue number fits with every status at $scale", (
      tester,
    ) async {
      await pump(
        tester,
        const SizedBox(
          width: 112,
          child: CoverCaption(
            label: "#1052",
            name: "Absolute Batman",
            status: StatusIndicatorIcons(
              isPulled: true,
              isCollected: true,
              isRead: true,
              isWishlisted: false,
              alignEnd: true,
              shrinkToFit: true,
            ),
          ),
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      final number = tester.getRect(find.text("#1052"));
      expect(number.width, greaterThan(30));
      expect(
        tester.getTopLeft(find.byType(StatusIndicatorIcons)).dx,
        greaterThanOrEqualTo(number.left + 30),
      );
      expect(
        find.descendant(
          of: find.byType(StatusIndicatorIcons),
          matching: find.byType(Icon),
        ),
        findsNWidgets(3),
      );
    });
  }

  testWidgets("the mark of a timeline is level with its row", (tester) async {
    await pump(
      tester,
      const TimelineRail(
        topInset: 4,
        bottomInset: 12,
        below: Colors.red,
        mark: SizedBox(key: ValueKey("mark"), width: 32, height: 32),
        child: Padding(
          padding: EdgeInsets.only(top: 4, bottom: 12),
          child: SizedBox(key: ValueKey("row"), width: 200, height: 100),
        ),
      ),
    );
    expect(
      tester.getCenter(find.byKey(const ValueKey("mark"))).dy,
      tester.getCenter(find.byKey(const ValueKey("row"))).dy,
    );
  });
}
