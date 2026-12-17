import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/providers/providers.dart";

extension AllSeriesIssues on SeriesRepository {
  /// Every issue of a series, over all pages.
  Future<List<IssueList>> getAllSeriesIssues(
    int seriesId, {
    bool forceRefresh = false,
  }) async {
    final issues = <IssueList>[];
    var page = 1;
    while (true) {
      final result = await getSeriesIssueList(
        seriesId,
        page: page,
        forceRefresh: forceRefresh,
      );
      issues.addAll(result.results);
      final next = result.nextPage;
      if (result.results.isEmpty || next == null || next <= page) return issues;
      page = next;
    }
  }
}

final allSeriesIssuesProvider = FutureProvider.autoDispose
    .family<List<IssueList>, int>(
      (ref, seriesId) =>
          ref.watch(catalogRepositoryProvider).getAllSeriesIssues(seriesId),
    );
