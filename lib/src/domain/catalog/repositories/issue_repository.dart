import "package:dio/dio.dart";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/core/constants/pagination.dart";

abstract class IssueRepository {
  Future<List<IssueList>> getWeeklyReleasesForDate(
    DateTime date, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  Future<List<IssueList>> getFocReleasesForDate(
    DateTime date, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  /// The publisher group of each of [seriesIds] that can be found out, by
  /// [publisherGroupName]. Those of series opened before are stored. Others
  /// are looked up in the releases of the main publishers in the [week] of
  /// their store dates, or of their final order cutoffs with [foc]. It is not
  /// complete when a list could not be loaded.
  Future<SeriesPublishers> getSeriesPublishers(
    Iterable<int> seriesIds, {
    DateTime? week,
    bool foc = false,
    CancelToken? cancelToken,
  });

  Future<IssueDetails> getIssueDetails(
    int issueId, {
    bool forceRefresh = false,
  });

  Future<CatalogPage<IssueList>> searchIssues(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<CatalogPage<IssueList>> searchIssuesByUpc(
    String upc, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<CatalogPage<IssueList>> searchIssuesByUpcPrefix(
    String prefix, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });
}
