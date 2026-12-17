import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/database_ids_section.dart";

void main() {
  test("each site's ID leads to the page of the right kind", () {
    expect(
      DatabaseEntity.issue.comicVineUri(6).toString(),
      "https://comicvine.gamespot.com/issue/4000-6/",
    );
    expect(
      DatabaseEntity.series.comicVineUri(18166).toString(),
      "https://comicvine.gamespot.com/volume/4050-18166/",
    );
    expect(
      DatabaseEntity.creator.comicVineUri(40439).toString(),
      "https://comicvine.gamespot.com/person/4040-40439/",
    );
    expect(
      DatabaseEntity.arc.comicVineUri(56023).toString(),
      "https://comicvine.gamespot.com/story-arc/4045-56023/",
    );
    expect(
      DatabaseEntity.team.gcdUri(1407).toString(),
      "https://www.comics.org/group/1407/",
    );
    expect(
      DatabaseEntity.series.gcdUri(3029).toString(),
      "https://www.comics.org/series/3029/",
    );
    expect(DatabaseEntity.universe.comicVineUri(1), isNull);
    expect(DatabaseEntity.arc.gcdUri(1), isNull);
    expect(DatabaseEntity.imprint.gcdUri(1), isNull);
  });

  testWidgets("IDs with a page open it, and holding one copies it", (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          copied = (call.arguments as Map)["text"] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DatabaseIdsSection(
              entity: DatabaseEntity.arc,
              metronId: 12,
              metronUrl: "https://metron.cloud/arc/some-arc/",
              comicVineId: 56023,
              gcdId: 77,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.open_in_new), findsNWidgets(2));
    // The GCD has no pages for story arcs, so its number is only copied.
    expect(find.byIcon(Icons.copy_outlined), findsOneWidget);
    expect(find.textContaining("hold to copy"), findsOneWidget);

    await tester.longPress(find.text("56023"));
    expect(copied, "56023");
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });
}
