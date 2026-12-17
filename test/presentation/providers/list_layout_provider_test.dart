import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> hydrate() async {
    container.read(listLayoutProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  final seriesKey = ListLayoutKeys.of(
    SortPreferenceContext.seriesDetailsIssues,
  );
  final weeklyKey = ListLayoutKeys.of(SortPreferenceContext.releasesWeekly);

  test("lists start as they were: rows, and reading lists as covers", () async {
    await hydrate();
    expect(container.read(listAsCoversProvider(weeklyKey)), isFalse);
    expect(container.read(listAsCoversProvider(seriesKey)), isFalse);
    expect(
      container.read(listAsCoversProvider(ListLayoutKeys.readingList)),
      isTrue,
    );
    expect(
      container.read(listAsCoversProvider(ListLayoutKeys.orderedReadingList)),
      isFalse,
    );
  });

  test("each page keeps its own choice, and it is stored", () async {
    await hydrate();
    container.read(listLayoutProvider.notifier).toggle(weeklyKey);
    container
        .read(listLayoutProvider.notifier)
        .toggle(ListLayoutKeys.readingList);
    expect(container.read(listAsCoversProvider(weeklyKey)), isTrue);
    expect(container.read(listAsCoversProvider(seriesKey)), isFalse);
    expect(
      container.read(listAsCoversProvider(ListLayoutKeys.readingList)),
      isFalse,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final again = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(again.dispose);
    again.read(listLayoutProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(again.read(listAsCoversProvider(weeklyKey)), isTrue);
    expect(
      again.read(listAsCoversProvider(ListLayoutKeys.readingList)),
      isFalse,
    );
  });

  test("the series page keeps the covers chosen before", () async {
    await db.settingsDao.setString(SettingsKeys.seriesIssuesAsGrid, "true");
    await hydrate();
    expect(container.read(listAsCoversProvider(seriesKey)), isTrue);
  });

  test("a choice made before the stored ones are read is kept", () async {
    await db.settingsDao.setString(
      SettingsKeys.listsAsCovers,
      "[\"$weeklyKey\"]",
    );
    container.read(listLayoutProvider.notifier).toggle(seriesKey);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(listAsCoversProvider(seriesKey)), isTrue);
    expect(container.read(listAsCoversProvider(weeklyKey)), isTrue);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets("the layout button sits after sort at scale $scale", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Center(
                child: ListHeader(
                  count: 218,
                  unit: "comic",
                  sortLabel: "Newest first · Publisher",
                  onSortTap: () {},
                  layoutKey: weeklyKey,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final toggle = find.byTooltip("Show as covers");
      // Its tap target reaches past the button it shows, to the margin.
      expect(tester.getTopRight(toggle).dx, lessThanOrEqualTo(360 - 16));
      expect(tester.getTopRight(toggle).dx, greaterThan(360 - 16 - 12));
      expect(
        tester.getTopRight(find.byType(FilledButton)).dx,
        lessThan(tester.getTopLeft(toggle).dx),
      );

      await tester.tap(toggle);
      await tester.pump();
      expect(find.byTooltip("Show as a list"), findsOneWidget);
    });
  }
}
