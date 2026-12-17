import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:intl/date_symbol_data_local.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/widgets/reading_week.dart";

void main() {
  setUpAll(initializeDateFormatting);

  Future<void> pump(WidgetTester tester, {String? title}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyReadActivityProvider.overrideWith(
            (ref) => Stream.value({today: 2}),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 360, child: ReadingWeek(title: title)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("beside a title the streak sits at the end of the row", (
    tester,
  ) async {
    await pump(tester, title: "Stats");
    final card = tester.getRect(find.byType(ReadingWeek));
    final streak = tester.getRect(find.text("1"));
    expect(card.right - streak.right, lessThan(24));
  });

  testWidgets("on its own the streak starts the row", (tester) async {
    await pump(tester);
    final card = tester.getRect(find.byType(ReadingWeek));
    final flame = tester.getRect(find.byIcon(Icons.local_fire_department));
    expect(flame.left - card.left, lessThan(24));
  });
}
