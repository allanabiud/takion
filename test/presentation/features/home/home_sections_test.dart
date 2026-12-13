import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/presentation/features/home/providers/home_sections_provider.dart";
import "package:takion/src/presentation/features/home/widgets/home_customize_sheet.dart";

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test("the order and what is off are kept", () async {
    final first = open();
    await first.read(homeSectionsProvider.future);
    final notifier = first.read(homeSectionsProvider.notifier);
    await notifier.move(0, 2);
    await notifier.setShown(HomeSection.browse, isShown: false);

    final saved = await open().read(homeSectionsProvider.future);
    expect(saved.take(3).map((s) => s.section), [
      HomeSection.continueReading,
      HomeSection.readingWeek,
      HomeSection.trending,
    ]);
    expect(saved, hasLength(HomeSection.values.length));
    expect(
      saved.singleWhere((s) => s.section == HomeSection.browse).isShown,
      isFalse,
    );

    await notifier.reset();
    expect(
      await open().read(homeSectionsProvider.future),
      HomeSectionsNotifier.initial,
    );
  });

  test("new sections join a saved order, and unknown ones are left out", () {
    final settings = HomeSectionsNotifier.decode(
      '[{"id":"nextWeek","shown":true},{"id":"gone","shown":true},'
      '{"id":"thisWeek","shown":false}]',
    );
    final order = [for (final setting in settings) setting.section];
    expect(order.toSet(), HomeSection.values.toSet());
    expect(order, hasLength(HomeSection.values.length));
    expect(
      order.indexOf(HomeSection.suggestions),
      order.indexOf(HomeSection.thisWeek) + 1,
    );
    expect(
      settings.singleWhere((s) => s.section == HomeSection.thisWeek).isShown,
      isFalse,
    );
  });

  test("a setting that cannot be read gives the usual page", () {
    for (final saved in [null, "", "{}", "[1]", "nonsense"]) {
      expect(HomeSectionsNotifier.decode(saved), HomeSectionsNotifier.initial);
    }
  });

  testWidgets("the sheet turns sections off and moves them", (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    final container = open();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showHomeCustomizeSheet(context),
                child: const Text("Open"),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Open"));
    await tester.pumpAndSettle();

    await tester.tap(find.text("Trending"));
    await tester.pumpAndSettle();
    expect(container.read(homeSectionsProvider).value!.first, (
      section: HomeSection.trending,
      isShown: false,
    ));

    final handles = find.byIcon(Icons.drag_handle_rounded);
    final step =
        tester.getCenter(handles.at(1)) - tester.getCenter(handles.at(0));
    final drag = await tester.startGesture(tester.getCenter(handles.first));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 6; i++) {
      await drag.moveBy(step / 4);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      container.read(homeSectionsProvider).value!.first.section,
      HomeSection.continueReading,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
