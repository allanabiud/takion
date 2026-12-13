import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/zoomable_image.dart";

void main() {
  testWidgets("double-tap zooms in, and again zooms out", (tester) async {
    final zoomed = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZoomableImage(imageUrl: "", onZoomChanged: zoomed.add),
        ),
      ),
    );

    Future<void> doubleTap() async {
      final center = tester.getCenter(find.byType(ZoomableImage));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await doubleTap();
    expect(zoomed, [true]);
    await doubleTap();
    expect(zoomed, [true, false]);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
