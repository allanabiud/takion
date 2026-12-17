import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:intl/date_symbol_data_local.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/stats_screen.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/library/widgets/period_stats_sections.dart";
import "package:takion/src/presentation/features/library/widgets/reading_goal_card.dart";
import "package:takion/src/presentation/features/library/widgets/reading_week.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/settings/providers/reading_goal_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class _FakeReadingGoalNotifier extends ReadingGoalNotifier {
  final ReadingGoal? goal;
  _FakeReadingGoalNotifier(this.goal);

  @override
  Future<ReadingGoal?> build() async => goal;
}

int _reads(LibraryFilter filter) => switch (filter) {
  LibraryFilter.week => 3,
  LibraryFilter.month => 14,
  LibraryFilter.year => 160,
  LibraryFilter.allTime => 1234,
};

const _rankings = PeriodRankings(
  series: [
    RankedEntity(id: 1, name: "Absolute Batman", count: 9),
    RankedEntity(id: 2, name: "Saga", count: 4),
  ],
  publishers: [RankedEntity(id: 1, name: "DC Comics", count: 9)],
);

const _collectedRankings = PeriodRankings(
  publishers: [RankedEntity(id: 2, name: "Image Comics", count: 3)],
);

Map<DateTime, int> _perDay() {
  final now = DateTime.now();
  return {
    for (var i = 20; i >= 0; i -= 3)
      DateTime(now.year, now.month, now.day - i): i % 4 + 1,
  };
}

/// Overrides with everything the page needs, so that no database is involved.
/// The library totals never depend on the period.
Widget _app(Widget page) => ProviderScope(
  overrides: [
    readingPeriodStatsProvider.overrideWith(
      (ref, filter) => Stream.value(
        ReadingPeriodStats(
          reads: _reads(filter),
          previousReads: filter == LibraryFilter.allTime ? null : 1,
          activeDays: 5,
          previousActiveDays: 7,
          bestStreak: 4,
          currentStreak: 2,
          longestStreak: 11,
          seriesRead: 6,
          rereads: 1,
          ratings: const {5: 4, 4: 6, 3: 1},
          readsPerDay: _perDay(),
          rankings: _rankings,
          recent: const [],
        ),
      ),
    ),
    collectionPeriodStatsProvider.overrideWith(
      (ref, filter) => Stream.value(
        CollectionPeriodStats(
          added: _reads(filter),
          previousAdded: 20,
          value: 1234.5,
          previousValue: 1200,
          newSeries: 2,
          pulls: 8,
          addedPerDay: _perDay(),
          rankings: _collectedRankings,
        ),
      ),
    ),
    dailyReadActivityProvider.overrideWith((ref) => Stream.value(_perDay())),
    collectionStatsProvider.overrideWith(
      (ref) => Stream.value(
        const CollectionStats(
          totalItems: 900,
          totalQuantity: 900,
          readCount: 400,
          wishlistCount: 25,
          unreadCount: 600,
          totalValue: r"$4,150.00",
          byFormat: [CollectionStatsByFormat(bookFormat: "PRINT", count: 900)],
        ),
      ),
    ),
    activeSubscriptionsProvider.overrideWith((ref) => Stream.value(const [])),
    readingGoalProvider.overrideWith(() => _FakeReadingGoalNotifier(null)),
    // Covers of the top series, which never ask Metron here.
    seriesCoverImageProvider.overrideWith((ref, id) => Stream.value(null)),
    publisherImageStreamProvider.overrideWith((ref, id) => Stream.value(null)),
    characterImageStreamProvider.overrideWith((ref, id) => Stream.value(null)),
    creatorImageStreamProvider.overrideWith((ref, id) => Stream.value(null)),
  ],
  child: MaterialApp(home: page),
);

/// The main number of the reading and of the collecting section.
List<int> _totals(WidgetTester tester) => [
  for (final panel in tester.widgetList<TrendPanel>(find.byType(TrendPanel)))
    panel.total,
];

void main() {
  setUpAll(initializeDateFormatting);

  group("Stats", () {
    testWidgets("change with the period, without skeletons", (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const StatsScreen()));
      await tester.pumpAndSettle();
      expect(_totals(tester), [14]);
      expect(find.textContaining("last month"), findsOneWidget);

      for (final filter in [
        LibraryFilter.week,
        LibraryFilter.year,
        LibraryFilter.allTime,
      ]) {
        await tester.ensureVisible(find.text(filter.label));
        await tester.tap(find.text(filter.label));
        await tester.pump();
        expect(find.byType(SkeletonBox), findsNothing);
        await tester.pumpAndSettle();
        expect(_totals(tester), [_reads(filter)]);
        expect(tester.takeException(), isNull);
      }
      // The library's tab follows the same period.
      await tester.tap(find.text("Library"));
      await tester.pumpAndSettle();
      expect(_totals(tester), [_reads(LibraryFilter.allTime)]);
      expect(find.textContaining("Arrows compare"), findsNothing);
    });

    testWidgets("rank what was read, and on the library's tab what was "
        "collected", (tester) async {
      await tester.pumpWidget(_app(const StatsScreen()));
      await tester.pumpAndSettle();
      RankingSections shown() => tester.widget(find.byType(RankingSections));
      expect(shown().rankings, same(_rankings));
      await tester.tap(find.text("Library"));
      await tester.pumpAndSettle();
      expect(shown().rankings, same(_collectedRankings));
    });

    testWidgets("fit both tabs at the largest text", (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_app(const StatsScreen()));
      await tester.pumpAndSettle();
      for (final tab in ["Reading", "Library"]) {
        await tester.tap(find.text(tab).first);
        await tester.pumpAndSettle();
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(TabBarView), const Offset(0, -500));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    test("the streak lasts until the end of the next day", () {
      final now = DateTime(2026, 3, 10, 9);
      DateTime day(int day) => DateTime(2026, 3, day);
      expect(currentStreak({day(8): 1, day(9): 2}, now), 2);
      expect(currentStreak({day(9): 1, day(10): 2}, now), 2);
      expect(currentStreak({day(7): 1, day(8): 2}, now), 0);
      expect(currentStreak(const {}, now), 0);
    });

    testWidgets("ReadingGoalCard shows the goal", (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readingGoalProvider.overrideWith(
              () => _FakeReadingGoalNotifier(
                const ReadingGoal(target: 30, period: "monthly"),
              ),
            ),
            // Keep the widget test database-free: the real progress
            // provider subscribes to a drift query stream.
            readingGoalProgressProvider.overrideWith(
              (ref) => Stream<ReadingGoalProgress?>.value(null),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: ReadingGoalCard())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Reading goal"), findsOneWidget);
    });
  });
}
