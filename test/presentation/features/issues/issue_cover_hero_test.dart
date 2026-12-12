import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_cover_gallery_screen.dart";
import "package:takion/src/presentation/features/issues/issue_details/widgets/issue_cover_carousel.dart";

void main() {
  const covers = ["https://example.com/a.jpg", "https://example.com/b.jpg"];

  Future<void> openGallery(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) => Scaffold(
            body: IssueCoverCarousel(
              currentIssueId: 1,
              currentImageUrl: covers.first,
              slideDirection: 0,
              onTapCover: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const IssueCoverGalleryScreen(
                    imageUrls: covers,
                    heroTag: "issue-cover-1",
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(Hero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(IssueCoverGalleryScreen), findsOneWidget);
  }

  /// During a flight the hero is drawn in the overlay and the header shows an
  /// empty placeholder, so the header's own cover is missing.
  bool isFlying(WidgetTester tester) {
    final hero = find.descendant(
      of: find.byType(IssueCoverCarousel, skipOffstage: false),
      matching: find.byType(Hero, skipOffstage: false),
    );
    return tester.any(hero) &&
        !tester.any(
          find.descendant(
            of: hero,
            matching: find.byType(Container, skipOffstage: false),
          ),
        );
  }

  Future<void> backGesture(String method, [double? progress]) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            "flutter/backgesture",
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(
                method,
                progress == null
                    ? null
                    : {
                        "touchOffset": [5.0, 300.0],
                        "progress": progress,
                        "swipeEdge": 0,
                      },
              ),
            ),
            (_) {},
          );

  testWidgets("cover flies back with the back button", (tester) async {
    await openGallery(tester);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(isFlying(tester), isTrue);
  });

  testWidgets("cover flies back with the Android back gesture", (tester) async {
    await openGallery(tester);
    await backGesture("startBackGesture", 0);
    await tester.pump();
    await backGesture("updateBackGestureProgress", 0.4);
    await tester.pump();

    expect(isFlying(tester), isTrue);

    await backGesture("commitBackGesture");
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(IssueCoverGalleryScreen), findsNothing);
    expect(isFlying(tester), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets("cover flies back from a variant", (tester) async {
    await openGallery(tester);
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Variant 1"), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(isFlying(tester), isTrue);
  });
}
