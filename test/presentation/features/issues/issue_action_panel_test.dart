import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_action_panel.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void expectCopyDetails() {
  for (final text in ["My 2 copies", "Print", r"$4.99", "Grade 9.8"]) {
    expect(find.text(text), findsOneWidget);
  }
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> show(
    WidgetTester tester, {
    bool enabled = true,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          seriesAllIssuesReadProvider.overrideWith((ref, _) async => false),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: IssueActionPanel(
              issueId: 1,
              enabled: enabled,
              issueContext: const ScrobbleIssueContext(
                seriesId: 10,
                seriesName: "Saga",
                issueNumber: "1",
                imageUrl: "https://example.com/1.jpg",
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> addComic() => CollectionCommandService(db).addToCollection(
    issueId: 1,
    seriesId: 10,
    quantityOwned: 2,
    pricePaid: 4.99,
    conditionGrade: "9.8",
  );

  testWidgets("rating and copy only show once they apply", (tester) async {
    await show(tester);
    expect(find.byTooltip("4 stars"), findsNothing);
    expect(find.textContaining("cop"), findsNothing);

    await tester.tap(find.text("Collected"));
    await settle(tester);
    expect(find.text("My copy"), findsOneWidget);
    expect(find.text("Print"), findsOneWidget);
    expect(find.byTooltip("4 stars"), findsNothing);
    // Adding is undone by tapping again.
    expect(find.text("Undo"), findsNothing);

    await tester.tap(find.text("Read"));
    await settle(tester);
    expect(find.byTooltip("4 stars"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("undo brings a removed comic back with its details", (
    tester,
  ) async {
    await addComic();
    await show(tester);
    expectCopyDetails();

    await tester.tap(find.text("Collected"));
    await settle(tester);
    expect(await db.libraryItemDao.getByIssueId(1), isNull);

    await tester.tap(find.text("Undo"));
    await settle(tester);
    final item = (await db.libraryItemDao.getByIssueId(1))!;
    expect(item.quantityOwned, 2);
    expect(item.pricePaid, 4.99);
    expect(item.conditionGrade, "9.8");
    expectCopyDetails();
    await closeApp(tester);
  });

  testWidgets("an accidental read can be undone before it is sent", (
    tester,
  ) async {
    await addComic();
    await show(tester);

    await tester.tap(find.text("Read"));
    await settle(tester);
    expect(find.text("Marked as read"), findsOneWidget);
    expect(await db.outboxDao.claimNextReady(accountId: "local-user"), isNull);

    await tester.tap(find.text("Undo"));
    await settle(tester);
    expect((await db.libraryItemDao.getByIssueId(1))!.isRead, isFalse);
    final queued = await db.select(db.outboxOperations).get();
    expect(queued.where((op) => op.entityType == "scrobble"), isEmpty);
    await closeApp(tester);
  });

  testWidgets("tapping the date of a read offers other dates", (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await show(tester, textScale: 2);
    await tester.tap(find.text("Read").first);
    await settle(tester);

    Future<void> openChoices() async {
      await tester.tap(find.byIcon(Icons.history), warnIfMissed: false);
      await settle(tester);
      expect(find.text("When did you read it?"), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await openChoices();
    await tester.tap(find.text("I don't remember"));
    await settle(tester);
    expect(find.text("Date unknown"), findsOneWidget);
    final item = (await db.libraryItemDao.getByIssueId(1))!;
    expect(item.isRead, isTrue);
    expect(item.firstReadAt, isNull);

    await openChoices();
    await tester.tap(find.text("Today"));
    await settle(tester);
    expect(find.text("Date unknown"), findsNothing);
    expect(await db.select(db.libraryReadLogs).get(), hasLength(1));
    final queued = await db.select(db.outboxOperations).get();
    expect(queued.where((op) => op.entityType == "scrobble"), hasLength(1));
    await closeApp(tester);
  });

  testWidgets("moving an owned comic to the wishlist asks first", (
    tester,
  ) async {
    await addComic();
    await show(tester);

    await tester.tap(find.text("Wishlist"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Cancel"));
    await settle(tester);
    expect(await db.wishlistDao.getByIssueId(1), isNull);

    await tester.tap(find.text("Wishlist"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Move"));
    await settle(tester);
    expect(await db.wishlistDao.getByIssueId(1), isNotNull);
    expect(find.text("Moved to wishlist"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("switches do nothing while the issue loads", (tester) async {
    await show(tester, enabled: false);
    await tester.tap(find.text("Collected"));
    await settle(tester);
    expect(await db.libraryItemDao.getByIssueId(1), isNull);
    await closeApp(tester);
  });

  testWidgets("fits a small phone with large text", (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await addComic();
    await show(tester, textScale: 2);
    await tester.tap(find.text("Read"));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });
}
