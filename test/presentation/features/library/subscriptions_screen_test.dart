import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/subscriptions_screen.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  SubscribedSeries series(int id, String name, {required bool isEnded}) =>
      SubscribedSeries(
        series: SeriesList(
          id: id,
          name: name,
          volume: 1,
          yearBegan: 2020,
          coverImage: " ",
        ),
        isEnded: isEnded,
        isQuiet: false,
      );

  testWidgets("swipes between all, ongoing and ended, with the tabs pinned", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          subscribedSeriesProvider.overrideWith(
            (ref) => Stream.value([
              series(1, "Still going", isEnded: false),
              series(2, "All over", isEnded: true),
            ]),
          ),
        ],
        child: const MaterialApp(home: SubscriptionsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final tabs = find.byType(ConnectedTabBar);
    final tabsTop = tester.getRect(tabs).top;
    expect(find.text("Still going").hitTestable(), findsOneWidget);
    expect(find.text("All over").hitTestable(), findsOneWidget);

    await tester.fling(find.byType(TabBarView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text("Still going").hitTestable(), findsOneWidget);
    expect(find.text("All over").hitTestable(), findsNothing);

    await tester.fling(find.byType(TabBarView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text("All over").hitTestable(), findsOneWidget);
    expect(find.text("Still going").hitTestable(), findsNothing);

    await tester.drag(find.text("All over"), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getRect(tabs).top, tabsTop);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
