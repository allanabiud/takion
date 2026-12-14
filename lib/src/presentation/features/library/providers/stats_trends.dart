import "package:intl/intl.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";

class TrendPoint {
  const TrendPoint({
    required this.label,
    required this.description,
    required this.count,
    String? shortLabel,
    this.year = "",
  }) : shortLabel = shortLabel ?? label;

  /// Shown on the axis. Empty where there is no room for one.
  final String label;

  /// For bars that are too thin for [label].
  final String shortLabel;

  /// Below the label of the first month of each year.
  final String year;

  /// Which day, month or year this is, in full.
  final String description;
  final int count;
}

/// Groups daily counts into the bars of a chart, including empty ones: days
/// for a week or month, months for a year, and months or years for all time
/// depending on whether it goes back more than three years.
List<TrendPoint> buildTrend(
  Map<DateTime, int> perDay,
  LibraryFilter filter,
  DateTime now,
) {
  TrendPoint day(DateTime date, String label) => TrendPoint(
    label: label,
    description: DateFormatter.comicDate(date),
    count: perDay[date] ?? 0,
  );

  List<TrendPoint> months(
    DateTime first,
    int count, {
    bool showsYears = false,
  }) {
    // More than a year of months has no room for their names.
    final hasNames = count <= 12;
    final totals = <DateTime, int>{};
    for (final MapEntry(key: date, value: reads) in perDay.entries) {
      final month = DateTime(date.year, date.month);
      totals[month] = (totals[month] ?? 0) + reads;
    }
    return [
      for (var i = 0; i < count; i++)
        () {
          final month = DateTime(first.year, first.month + i);
          return TrendPoint(
            label: hasNames ? DateFormatter.monthAbbrev(month) : "",
            shortLabel: hasNames ? DateFormat("LLLLL").format(month) : "",
            year: showsYears && (month.month == 1 || i == 0 && month.month < 10)
                ? "${month.year}"
                : "",
            description: DateFormat.yMMMM().format(month),
            count: totals[month] ?? 0,
          );
        }(),
    ];
  }

  switch (filter) {
    case LibraryFilter.week:
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      return [
        for (var i = 0; i < 7; i++)
          () {
            final date = DateTime(monday.year, monday.month, monday.day + i);
            return day(date, DateFormatter.weekdayAbbrev(date));
          }(),
      ];
    case LibraryFilter.month:
      final days = DateTime(now.year, now.month + 1, 0).day;
      return [
        for (var i = 1; i <= days; i++)
          day(
            DateTime(now.year, now.month, i),
            i == 1 || (i % 5 == 0 && i <= days) ? "$i" : "",
          ),
      ];
    case LibraryFilter.year:
      return months(DateTime(now.year), 12);
    case LibraryFilter.allTime:
      final first = perDay.keys.fold(now, (a, b) => b.isBefore(a) ? b : a);
      final span = (now.year - first.year) * 12 + now.month - first.month + 1;
      if (span <= 36) {
        final shown = span < 6 ? 6 : span;
        return months(
          DateTime(now.year, now.month - shown + 1),
          shown,
          showsYears: true,
        );
      }
      final totals = <int, int>{};
      for (final MapEntry(key: date, value: reads) in perDay.entries) {
        totals[date.year] = (totals[date.year] ?? 0) + reads;
      }
      final years = now.year - first.year + 1;
      final labelEvery = (years / 8).ceil();
      return [
        for (var i = 0; i < years; i++)
          TrendPoint(
            label: (years - 1 - i) % labelEvery == 0 ? "${first.year + i}" : "",
            description: "${first.year + i}",
            count: totals[first.year + i] ?? 0,
          ),
      ];
  }
}

/// Totals for each day of the week, Monday first.
List<MapEntry<String, int>> totalsByWeekday(Map<DateTime, int> perDay) {
  final totals = List.filled(7, 0);
  for (final MapEntry(key: date, value: count) in perDay.entries) {
    totals[date.weekday - 1] += count;
  }
  // 1 January 2024 was a Monday.
  return [
    for (var i = 0; i < 7; i++)
      MapEntry(
        DateFormatter.weekdayAbbrev(DateTime(2024, 1, 1 + i)),
        totals[i],
      ),
  ];
}
