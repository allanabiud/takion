import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_card.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

IssueList _issue(int id, {int seriesId = 10}) => IssueList(
  id: id,
  name: "Saga #$id",
  number: "$id",
  series: Series(id: seriesId, name: "Saga", volume: 1, yearBegan: 2012),
  storeDate: null,
  coverDate: null,
  image: "",
  modified: null,
);

class _MockRepository extends Mock implements CatalogRepository {}

Finder findRow(String number) => find.byWidgetPredicate(
  (widget) => widget is IssueListTile && widget.issue.number == number,
);

void main() {
  late AppDatabase db;
  late _MockRepository repository;

  setUpAll(() {
    registerFallbackValue(<int>[]);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    // Rows without a cover look for one.
    repository = _MockRepository();
    when(() => repository.getSeriesIssueList(any())).thenAnswer(
      (_) async =>
          const CatalogPage<IssueList>(count: 0, currentPage: 1, results: []),
    );
    when(
      () => repository.getIssueDetails(any()),
    ).thenAnswer((_) async => const IssueDetails(id: 1, number: "1"));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          metronRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(home: child),
      ),
    );
    await settle(tester);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    await tester.runAsync(db.close);
    await tester.pump(const Duration(seconds: 1));
  }

  Widget applyButton(IssueBulkAction action) => Scaffold(
    body: Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () => applyToIssues(
          context: context,
          ref: ref,
          issues: [_issue(1), _issue(2)],
          action: action,
        ),
        child: const Text("apply"),
      ),
    ),
  );

  testWidgets("collects comics, and Undo puts the wishlist back", (
    tester,
  ) async {
    await tester.runAsync(
      () => WishlistCommandService(db).addToWishlist(issueId: 1, seriesId: 10),
    );
    await pump(tester, applyButton(IssueBulkAction.collect));
    await tester.tap(find.text("apply"));
    await settle(tester);

    expect(find.text("2 comics added to your collection"), findsOneWidget);
    await tester.runAsync(() async {
      for (final id in [1, 2]) {
        final item = await db.libraryItemDao.getByIssueId(id);
        expect(item?.ownershipStatus, "owned");
        expect(await db.wishlistDao.getByIssueId(id), isNull);
      }
      // Held back for as long as Undo is offered.
      for (final op in await db.select(db.outboxOperations).get()) {
        expect(op.notBefore, isNotNull);
      }
    });

    await tester.tap(find.text("Undo"));
    await settle(tester);
    await tester.runAsync(() async {
      for (final id in [1, 2]) {
        final item = await db.libraryItemDao.getByIssueId(id);
        expect(item?.ownershipStatus, isNot("owned"));
      }
      expect(await db.wishlistDao.getByIssueId(1), isNotNull);
      expect(await db.wishlistDao.getByIssueId(2), isNull);
    });
    await closeApp(tester);
  });

  testWidgets("says so when there is nothing to change", (tester) async {
    await tester.runAsync(() async {
      final collection = CollectionCommandService(db);
      await collection.addToCollection(issueId: 1, seriesId: 10);
      await collection.addToCollection(issueId: 2, seriesId: 10);
    });
    await pump(tester, applyButton(IssueBulkAction.collect));
    await tester.tap(find.text("apply"));
    await settle(tester);

    expect(find.text("Nothing to change"), findsOneWidget);
    expect(find.text("Undo"), findsNothing);
    await closeApp(tester);
  });

  testWidgets("selecting a comic does not open it, and skip gets only it", (
    tester,
  ) async {
    final skipped = <int?>[];
    await pump(
      tester,
      PagedIssueListScaffold(
        title: "My pulls",
        issuesAsync: AsyncData([_issue(1), _issue(2)]),
        sortContext: SortPreferenceContext.releasesMyPulls,
        emptyMessage: "None",
        onRefresh: () async {},
        onSkip: (issues) async {
          skipped.addAll([for (final issue in issues) issue.id]);
          return true;
        },
      ),
    );
    await tester.tap(find.byTooltip("Select comics"));
    await settle(tester);
    expect(find.text("0 selected"), findsOneWidget);

    await tester.tap(findRow("2"));
    await settle(tester);
    expect(find.text("1 selected"), findsOneWidget);

    await tester.tap(find.text("Skip"));
    await settle(tester);
    expect(skipped, [2]);
    expect(find.text("My pulls"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("last week's comics stay while the next week loads", (
    tester,
  ) async {
    Widget list(AsyncValue<List<IssueList>> issues) => PagedIssueListScaffold(
      title: "Weekly releases",
      issuesAsync: issues,
      sortContext: SortPreferenceContext.releasesWeekly,
      emptyMessage: "None",
      onRefresh: () async {},
    );
    await pump(tester, list(AsyncData([_issue(1)])));
    expect(findRow("1"), findsOneWidget);

    await pump(tester, list(const AsyncLoading()));
    expect(findRow("1"), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await pump(tester, list(AsyncData([_issue(2)])));
    expect(findRow("1"), findsNothing);
    expect(findRow("2"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("comics can be grouped by publisher and folded away", (
    tester,
  ) async {
    when(
      () => repository.getSeriesPublishers(
        any(),
        week: any(named: "week"),
        foc: any(named: "foc"),
        cancelToken: any(named: "cancelToken"),
      ),
    ).thenAnswer(
      (_) async => (publishers: {10: "Marvel", 11: "DC"}, isComplete: true),
    );
    await pump(
      tester,
      PagedIssueListScaffold(
        title: "Weekly releases",
        issuesAsync: AsyncData([
          _issue(1),
          _issue(2, seriesId: 11),
          _issue(3, seriesId: 12),
        ]),
        sortContext: SortPreferenceContext.releasesWeekly,
        emptyMessage: "None",
        onRefresh: () async {},
      ),
    );
    expect(find.text(otherPublishers), findsNothing);

    // Grouping is in the sort sheet.
    await tester.tap(find.byIcon(Icons.swap_vert));
    await settle(tester);
    expect(find.text("Sort and group"), findsOneWidget);
    await tester.tap(find.text("Group by publisher"));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.textContaining("· Publisher"), findsOneWidget);
    final headings = ["DC", "Marvel", otherPublishers];
    for (final name in headings) {
      expect(find.text(name), findsOneWidget);
    }
    // The same size, so by name, with the unknown last.
    final tops = [
      for (final name in headings) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(
      await tester.runAsync(
        () => db.settingsDao.getString(SettingsKeys.groupByPublisher),
      ),
      contains("releases_weekly"),
    );

    await tester.tap(find.text("Marvel"));
    await settle(tester);
    expect(findRow("1"), findsNothing);
    expect(findRow("2"), findsOneWidget);
    expect(findRow("3"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("a week can be shown as covers, still grouped", (tester) async {
    when(
      () => repository.getSeriesPublishers(
        any(),
        week: any(named: "week"),
        foc: any(named: "foc"),
        cancelToken: any(named: "cancelToken"),
      ),
    ).thenAnswer(
      (_) async => (publishers: {10: "Marvel", 11: "DC"}, isComplete: true),
    );
    await tester.runAsync(
      () => db.settingsDao.setString(
        SettingsKeys.groupByPublisher,
        "[\"releases_weekly\"]",
      ),
    );
    await pump(
      tester,
      PagedIssueListScaffold(
        title: "Weekly releases",
        issuesAsync: AsyncData([_issue(1), _issue(2, seriesId: 11)]),
        sortContext: SortPreferenceContext.releasesWeekly,
        emptyMessage: "None",
        onRefresh: () async {},
      ),
    );
    expect(find.byType(IssueCard), findsNothing);

    await tester.tap(find.byTooltip("Show as covers"));
    await settle(tester);
    expect(find.byType(IssueCard), findsNWidgets(2));
    expect(findRow("1"), findsNothing);
    expect(find.text("Marvel"), findsOneWidget);
    expect(find.text("DC"), findsOneWidget);
    expect(find.byTooltip("Show as a list"), findsOneWidget);
    expect(
      await tester.runAsync(
        () => db.settingsDao.getString(SettingsKeys.listsAsCovers),
      ),
      contains("releases_weekly"),
    );
    await closeApp(tester);
  });

  testWidgets("a publisher's heading stays at the top of its comics", (
    tester,
  ) async {
    when(
      () => repository.getSeriesPublishers(
        any(),
        week: any(named: "week"),
        foc: any(named: "foc"),
        cancelToken: any(named: "cancelToken"),
      ),
    ).thenAnswer(
      (_) async => (publishers: {10: "Marvel", 11: "DC"}, isComplete: true),
    );
    await tester.runAsync(
      () => db.settingsDao.setString(
        SettingsKeys.groupByPublisher,
        "[\"releases_weekly\"]",
      ),
    );
    await pump(
      tester,
      PagedIssueListScaffold(
        title: "Weekly releases",
        issuesAsync: AsyncData([
          for (var id = 1; id <= 30; id++) _issue(id),
          _issue(31, seriesId: 11),
        ]),
        sortContext: SortPreferenceContext.releasesWeekly,
        emptyMessage: "None",
        onRefresh: () async {},
      ),
    );
    final marvel = find.text("Marvel");
    expect(marvel, findsOneWidget);

    // Down into the middle of Marvel's comics, and its heading stays at the
    // top, whichever way the finger moves.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await settle(tester);
    expect(findRow("1").hitTestable(), findsNothing);
    final top = tester.getRect(marvel).top;
    for (final dy in const [-80.0, 60.0, -50.0]) {
      await tester.drag(find.byType(CustomScrollView), Offset(0, dy));
      await settle(tester);
      expect(marvel.hitTestable(), findsOneWidget);
      expect(tester.getRect(marvel).top, top);
    }
    await tester.tap(marvel);
    await settle(tester);
    expect(findRow("15"), findsNothing);
    expect(find.text("DC"), findsOneWidget);
    await closeApp(tester);
  });
}
