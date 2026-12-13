import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/route_arrival.dart";

void main() {
  late ValueNotifier<bool> isReady;

  Future<void> open(WidgetTester tester, {bool still = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Center(
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ValueListenableBuilder(
                    valueListenable: isReady,
                    builder: (_, isReady, _) => RouteArrival(
                      isReady: isReady,
                      builder: (_, showContent, coverKey) => Column(
                        children: [
                          if (showContent)
                            const Text("content")
                          else
                            const Text("loading"),
                          Hero(
                            key: coverKey,
                            tag: "cover",
                            child: const SizedBox.square(
                              dimension: 200,
                              child: Text("cover on the page"),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              child: const Hero(
                tag: "cover",
                child: SizedBox.square(dimension: 50, child: Text("row")),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("row"));
    await tester.pump();
  }

  setUp(() => isReady = ValueNotifier(false));
  tearDown(() => isReady.dispose());

  testWidgets("content that is there at the start arrives with the page", (
    tester,
  ) async {
    isReady.value = true;
    await open(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text("content"), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text("content"), findsOneWidget);
  });

  testWidgets("content that comes later waits, and the cover shows once", (
    tester,
  ) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 100));
    isReady.value = true;
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text("loading"), findsOneWidget);
      expect(find.text("cover on the page"), findsOneWidget);
    }
    await tester.pumpAndSettle();
    expect(find.text("content"), findsOneWidget);
    expect(find.text("cover on the page"), findsOneWidget);
  });

  testWidgets("content shows without animations too", (tester) async {
    isReady.value = true;
    await open(tester, still: true);
    await tester.pumpAndSettle();
    expect(find.text("content"), findsOneWidget);
  });
}
