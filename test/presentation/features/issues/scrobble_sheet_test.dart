import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/presentation/features/issues/widgets/scrobble_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));

  Future<void> openSheet(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          seriesAllIssuesReadProvider.overrideWith((ref, _) async => false),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showScrobbleSheet(
                  context: context,
                  ref: ref,
                  issueId: 1,
                  seriesId: 10,
                  seriesName: "Saga",
                  issueNumber: "1",
                  imageUrl: "https://example.com/1.jpg",
                ),
                child: const Text("open"),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
    await tester.pump(const Duration(seconds: 1));
  }

  int filledStars() => find.byIcon(Icons.star).evaluate().length;
  bool shown(IconData icon) => find.byIcon(icon).evaluate().isNotEmpty;

  /// Pumps one second of frames and returns each distinct state that was drawn.
  Future<List<String>> recordFrames(WidgetTester tester) async {
    final states = <String>[];
    for (var i = 0; i < 200; i++) {
      // The database needs real time as well as fake frames.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 5));
      final state = [
        if (shown(Icons.inventory_2)) "collected",
        if (shown(Icons.check_circle)) "read",
        if (shown(Icons.turned_in)) "wishlisted",
        "${filledStars()}",
      ].join(" ");
      if (states.isEmpty || states.last != state) states.add(state);
    }
    return states;
  }

  Future<void> markRead(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.check_circle_outline));
    await recordFrames(tester);
  }

  testWidgets("stars only show for a comic that is read", (tester) async {
    await openSheet(tester);
    expect(find.byTooltip("4 stars"), findsNothing);

    await markRead(tester);
    expect(find.byTooltip("4 stars").hitTestable(), findsOneWidget);

    await tester.tap(find.byIcon(Icons.check_circle));
    await recordFrames(tester);
    expect(find.byTooltip("4 stars"), findsNothing);
    await closeApp(tester);
  });

  testWidgets("quick successive edits never revert on screen", (tester) async {
    await openSheet(tester);

    await tester.tap(find.byIcon(Icons.inventory_2_outlined));
    await tester.tap(find.byIcon(Icons.check_circle_outline));

    expect(await recordFrames(tester), ["collected read 0"]);
    await closeApp(tester);
  });

  testWidgets("a rating picked during a save is kept", (tester) async {
    await openSheet(tester);
    await markRead(tester);

    await tester.tap(find.byIcon(Icons.inventory_2_outlined));
    await tester.tap(find.byTooltip("4 stars"));

    expect(await recordFrames(tester), ["collected read 4"]);
    await closeApp(tester);
  });

  testWidgets("clearing a rating sticks", (tester) async {
    await openSheet(tester);
    await markRead(tester);

    await tester.tap(find.byTooltip("4 stars"));
    await recordFrames(tester);
    await tester.tap(find.byTooltip("Clear rating"));

    expect(await recordFrames(tester), ["read 0"]);
    expect((await db.libraryItemDao.getByIssueId(1))!.rating, isNull);
    await closeApp(tester);
  });

  testWidgets("a rating is saved when the sheet closes straight away", (
    tester,
  ) async {
    await openSheet(tester);
    await markRead(tester);

    await tester.tap(find.byTooltip("3 stars"));
    Navigator.of(tester.element(find.byTooltip("3 stars"))).pop();
    await recordFrames(tester);

    expect((await db.libraryItemDao.getByIssueId(1))!.rating, 3);
    await closeApp(tester);
  });

  testWidgets("saving keeps details the sheet does not show", (tester) async {
    await CollectionCommandService(db).addToCollection(
      issueId: 1,
      seriesId: 10,
      quantityOwned: 3,
      conditionGrade: "9.8",
      notes: "Signed",
      purchaseDate: DateTime.utc(2026, 5, 2),
    );
    await openSheet(tester);
    await tester.tap(find.byIcon(Icons.check_circle_outline));
    await recordFrames(tester);

    final item = (await db.libraryItemDao.getByIssueId(1))!;
    expect(item.isRead, isTrue);
    expect(item.quantityOwned, 3);
    expect(item.conditionGrade, "9.8");
    expect(item.notes, "Signed");
    expect(item.purchaseDate, startsWith("2026-05-02"));
    await closeApp(tester);
  });
}
