import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/issues/issue_details_screen.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _Catalog extends Mock implements CatalogRepository {}

void main() {
  testWidgets("opening an issue does not load its neighbours", (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final catalog = _Catalog();
    when(() => catalog.getIssueDetails(any())).thenAnswer(
      (call) async => IssueDetails(
        id: call.positionalArguments.single as int,
        number: "2",
        series: const IssueDetailsSeries(id: 5, name: "Saga", volume: 1),
      ),
    );
    when(
      () => catalog.getSeriesIssueList(any(), page: any(named: "page")),
    ).thenAnswer(
      (_) async => CatalogPage<IssueList>(
        count: 3,
        currentPage: 1,
        results: [
          for (var i = 1; i <= 3; i++)
            IssueList(
              id: i,
              name: "Saga #$i",
              number: "$i",
              coverDate: null,
              storeDate: null,
              image: null,
              modified: null,
              series: null,
            ),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driftDatabaseProvider.overrideWithValue(db),
          catalogRepositoryProvider.overrideWithValue(catalog),
          metronRepositoryProvider.overrideWithValue(catalog),
        ],
        child: const MaterialApp(home: IssueDetailsScreen(issueId: 2)),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    // The neighbours are known, so there was a chance to load them.
    verify(
      () => catalog.getSeriesIssueList(5, page: any(named: "page")),
    ).called(greaterThan(0));
    verify(() => catalog.getIssueDetails(2)).called(1);
    verifyNever(() => catalog.getIssueDetails(1));
    verifyNever(() => catalog.getIssueDetails(3));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 10));
    await tester.runAsync(db.close);
  });
}
