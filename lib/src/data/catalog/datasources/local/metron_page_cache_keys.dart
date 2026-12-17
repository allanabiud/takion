import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/constants/pagination.dart";

/// The keys of stored pages. Changing one empties that cache.
abstract final class MetronPageCacheKeys {
  static String _query(String query) => query.trim().toLowerCase();
  static String _limit(int? limit) =>
      limit != null && limit > 0 ? "$limit" : "";
  static String _date(DateTime? date) =>
      date == null ? "" : DateFormatter.isoDate(date);

  /// Metron's weeks start on Sunday.
  static String week(DateTime date) {
    final sunday = DateTime(date.year, date.month, date.day - date.weekday % 7);
    return "${sunday.year}-${sunday.month}-${sunday.day}";
  }

  static String publisherWeek(
    DateTime date,
    String publisherName, {
    required bool foc,
  }) => "${foc ? "foc" : "store"}:${week(date)}:${_query(publisherName)}";

  static String search(
    String query,
    int page, [
    int limit = metronDefaultPageSize,
  ]) => "${_query(query)}::p$page:l${_limit(limit)}";

  static String list(String name, int page, int limit) =>
      "$name:p$page:l${_limit(limit)}:m";

  static String listOf(String name, int id, int page, int limit) =>
      "$name:$id:p$page:l${_limit(limit)}";

  static String seriesIssueList(
    int seriesId,
    int page,
    int limit, {
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
  }) =>
      "${listOf("series_issue_list", seriesId, page, limit)}"
      ":o${ordering?.trim() ?? ""}"
      ":a${_date(storeDateGte)}:b${_date(storeDateLte)}";

  static String readingList(
    int page,
    int limit, {
    String? name,
    String? listType,
    String? attributionSource,
    String? publisher,
  }) =>
      "reading_list:${name != null ? "${_query(name)}::" : ""}"
      "p$page:l${_limit(limit)}:m"
      ":lt${_query(listType ?? "")}"
      ":as${_query(attributionSource ?? "")}"
      ":pu${_query(publisher ?? "")}";
}
