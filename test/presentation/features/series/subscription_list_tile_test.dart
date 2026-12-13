import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/series/widgets/subscription_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  final now = DateTime.now();
  DateTime day(int offset) => DateTime(now.year, now.month, now.day + offset);

  Future<void> pump(
    WidgetTester tester,
    SubscribedSeries subscription, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [driftDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                SubscriptionListTile(
                  subscription: subscription,
                  isFirst: true,
                  isLast: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  SubscribedSeries subscription({int? next, int? latest}) => SubscribedSeries(
    series: const SeriesList(
      id: 1,
      name: "The Amazing Spider-Man Omnibus Collection",
      volume: 1,
      yearBegan: 2022,
      coverImage: " ",
    ),
    isEnded: false,
    isQuiet: false,
    nextIssue: next == null ? null : (id: 12, number: "12", date: day(next)),
    latestIssue: latest == null
        ? null
        : (id: 11, number: "11", date: day(latest)),
  );

  testWidgets("shows the next comic and how long it takes", (tester) async {
    await pump(tester, subscription(next: 5, latest: -20));
    expect(find.text("#12"), findsOneWidget);
    expect(find.text("5 days"), findsOneWidget);
    expect(find.text("#11"), findsNothing);
    await close(tester);
  });

  testWidgets("shows the newest comic when none is announced", (tester) async {
    await pump(tester, subscription(latest: -20));
    expect(find.text("#11"), findsOneWidget);
    expect(find.textContaining("Out since"), findsOneWidget);
    await close(tester);
  });

  testWidgets("fits large text", (tester) async {
    await pump(tester, subscription(next: 1), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.text("Tomorrow"), findsOneWidget);
    await close(tester);
  });

  test("uses the cover of the next comic, or else of the newest", () async {
    String iso(int offset) => day(offset).toIso8601String().substring(0, 10);
    Future<void> issue(int id, int series, int offset, String? image) => db
        .into(db.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: Value(id),
            number: "$id",
            seriesId: Value(series),
            storeDate: Value(iso(offset)),
            imageUrl: Value(image),
          ),
        );
    for (final id in [1, 2]) {
      await PullListCommandService(db).subscribe(seriesId: id);
    }
    await issue(11, 1, -40, "old");
    await issue(12, 1, -10, "new");
    await issue(13, 1, 4, null);
    await issue(14, 1, 32, "later");
    await issue(21, 2, -10, "out");
    await issue(22, 2, 4, "next");

    final rows = await db.subscriptionDao.watchSubscribedSeries().first;
    final first = rows.firstWhere((row) => row.id == 1);
    expect((first.nextIssue?.id, first.latestIssue?.id), (13, 12));
    expect(first.cover, "new");
    expect(rows.firstWhere((row) => row.id == 2).cover, "next");
  });
}
