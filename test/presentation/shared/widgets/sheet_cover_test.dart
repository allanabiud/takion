import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/detail_header.dart";
import "package:takion/src/presentation/shared/widgets/sheet_cover.dart";

void main() {
  testWidgets("a cover under the sheet stays there when going back", (
    tester,
  ) async {
    const cover = ValueKey("cover");
    final navigator = GlobalKey<NavigatorState>();
    Widget hero({Key? key}) => Hero(
      tag: "cover",
      child: SizedBox.square(key: key, dimension: 60),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(body: hero()),
      ),
    );

    Future<void> open() async {
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: SheetCoverScope(
              child: Stack(
                children: [
                  SheetCoverHero(child: hero(key: cover)),
                  DraggableScrollableSheet(
                    initialChildSize: DetailLayout.sheetSize,
                    minChildSize: DetailLayout.sheetSize,
                    maxChildSize: DetailLayout.sheetMaxSize,
                    builder: (_, controller) => ListView(
                      controller: controller,
                      children: const [SizedBox(height: 2000)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Whether the cover has left its page to fly above it.
    Future<bool> fliesBack() async {
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final flies = find
          .descendant(
            of: find.byType(SheetCoverScope),
            matching: find.byKey(cover),
          )
          .evaluate()
          .isEmpty;
      await tester.pumpAndSettle();
      return flies;
    }

    await open();
    expect(await fliesBack(), isTrue);

    await open();
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(await fliesBack(), isFalse);
  });
}
