import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_shelf.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  Future<double> shelfHeight(
    WidgetTester tester, {
    required int? total,
    required Stream<Map<int, ({int owned, int read, int unread})>> progress,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [seriesProgressProvider.overrideWith((ref) => progress)],
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SeriesShelf(seriesId: 5, total: total),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return tester.getSize(find.byType(SeriesShelf)).height;
  }

  testWidgets("keeps its place while the series is not known yet", (
    tester,
  ) async {
    final loading = await shelfHeight(
      tester,
      total: null,
      progress: const Stream.empty(),
    );
    expect(find.byType(SkeletonLine), findsNWidgets(3));
    expect(find.text("Missing"), findsOneWidget);
    expect(find.byType(ComicSpines), findsNothing);

    await tester.pumpWidget(const SizedBox());
    final loaded = await shelfHeight(
      tester,
      total: 10,
      progress: Stream.value({5: (owned: 4, read: 3, unread: 2)}),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ComicSpines), findsOneWidget);
    expect(find.text("5"), findsOneWidget);
    expect(loaded, closeTo(loading, 1));
  });
}
