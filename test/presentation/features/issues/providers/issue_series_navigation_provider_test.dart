import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/issues/issue_details/providers/issue_series_navigation_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _Catalog extends Mock implements CatalogRepository {}

void main() {
  const pageSize = 3;

  /// [stored] issues are cached, while Metron has [current].
  Future<(IssueSeriesNavResult, int)> neighbours(
    int issueId, {
    required int stored,
    required int current,
  }) async {
    final catalog = _Catalog();
    final refreshed = <int>{};
    when(
      () => catalog.getIssueDetails(any()),
    ).thenAnswer((_) async => IssueDetails(id: issueId, number: "$issueId"));
    when(
      () => catalog.getSeriesIssueList(
        any(),
        page: any(named: "page"),
        forceRefresh: any(named: "forceRefresh"),
      ),
    ).thenAnswer((call) async {
      final page = call.namedArguments[#page] as int;
      if (call.namedArguments[#forceRefresh] as bool) refreshed.add(page);
      // Pages that are not stored come from Metron.
      final isStored = (page - 1) * pageSize < stored;
      final count = refreshed.contains(page) || !isStored ? current : stored;
      return CatalogPage<IssueList>(
        count: count,
        currentPage: page,
        realPageSize: page * pageSize < count ? pageSize : null,
        results: [
          for (
            var id = (page - 1) * pageSize + 1;
            id <= page * pageSize && id <= count;
            id++
          )
            IssueList(
              id: id,
              name: "Saga #$id",
              number: "$id",
              coverDate: null,
              storeDate: null,
              image: null,
              modified: null,
              series: null,
            ),
        ],
      );
    });
    final container = ProviderContainer(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(catalog),
        metronRepositoryProvider.overrideWithValue(catalog),
      ],
    );
    addTearDown(container.dispose);
    final provider = issueSeriesNavigationProvider(
      IssueSeriesNavArgs(seriesId: 5, issueId: issueId),
    );
    container.listen(provider, (_, _) {});
    return (await container.read(provider.future), refreshed.length);
  }

  test("finds neighbours across pages without refreshing", () async {
    final (result, refreshes) = await neighbours(4, stored: 8, current: 8);
    expect((result.previousIssueId, result.nextIssueId), (3, 5));
    expect(refreshes, 0);
  });

  test("finds an issue that is newer than the stored list", () async {
    final (onFirstPage, _) = await neighbours(2, stored: 1, current: 3);
    expect((onFirstPage.previousIssueId, onFirstPage.nextIssueId), (1, 3));

    final (onNewPage, refreshes) = await neighbours(7, stored: 3, current: 8);
    expect((onNewPage.previousIssueId, onNewPage.nextIssueId), (6, 8));
    expect(refreshes, 2);

    // Page 2 was stored when it ended at issue 5.
    final (afterPartPage, _) = await neighbours(7, stored: 5, current: 8);
    expect((afterPartPage.previousIssueId, afterPartPage.nextIssueId), (6, 8));
  });

  test("an issue Metron does not list has no neighbours", () async {
    final (result, refreshes) = await neighbours(99, stored: 3, current: 3);
    expect((result.previousIssueId, result.nextIssueId), (null, null));
    expect(refreshes, 1);
  });
}
