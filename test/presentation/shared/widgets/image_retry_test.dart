import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/image_retry.dart";

void main() {
  testWidgets("a picture that failed is tried twice more", (tester) async {
    late VoidCallback fail;
    await tester.pumpWidget(
      MaterialApp(
        home: ImageRetry(
          url: "https://example.com/1.jpg",
          builder: (context, attempt, onFailed) {
            fail = onFailed;
            return Text("$attempt");
          },
        ),
      ),
    );
    expect(find.text("0"), findsOneWidget);
    fail();
    await tester.pump(const Duration(seconds: 3));
    expect(find.text("1"), findsOneWidget);
    fail();
    await tester.pump(const Duration(seconds: 15));
    expect(find.text("2"), findsOneWidget);
    fail();
    await tester.pump(const Duration(minutes: 1));
    expect(find.text("2"), findsOneWidget);
  });
}
