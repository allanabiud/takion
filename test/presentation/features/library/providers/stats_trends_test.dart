import "package:flutter_test/flutter_test.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";

void main() {
  final now = DateTime(2026, 9, 23);

  List<int> counts(Map<DateTime, int> perDay, LibraryFilter filter) =>
      buildTrend(perDay, filter, now).map((point) => point.count).toList();

  test("groups by day, month and year", () {
    final perDay = {DateTime(2026, 9, 21): 2, DateTime(2026, 9, 22): 1};
    expect(counts(perDay, LibraryFilter.week), [2, 1, 0, 0, 0, 0, 0]);

    final month = counts(perDay, LibraryFilter.month);
    expect(month, hasLength(30));
    expect(month[20], 2);

    final year = counts(perDay, LibraryFilter.year);
    expect(year, hasLength(12));
    expect(year[8], 3);
  });

  test(
    "all time shows months for a short history and years for a long one",
    () {
      expect(counts({DateTime(2026, 8, 1): 4}, LibraryFilter.allTime), [
        0, 0, 0, 0, 4, 0, //
      ]);
      final years = buildTrend(
        {DateTime(2023, 2, 1): 4, DateTime(2026, 1, 5): 1},
        LibraryFilter.allTime,
        now,
      );
      expect(years.map((point) => (point.label, point.count)), [
        ("2023", 4),
        ("2024", 0),
        ("2025", 0),
        ("2026", 1),
      ]);
    },
  );

  test("all time names each year once, where there is room", () {
    List<String> years(DateTime first) => [
      for (final point in buildTrend({first: 4}, LibraryFilter.allTime, now))
        if (point.year.isNotEmpty) point.year,
    ];
    expect(years(DateTime(2024, 8)), ["2024", "2025", "2026"]);
    // It would run into the next one.
    expect(years(DateTime(2024, 11)), ["2025", "2026"]);
  });

  test("totals by weekday start on Monday", () {
    final totals = totalsByWeekday({
      DateTime(2026, 9, 21): 2,
      DateTime(2026, 9, 14): 1,
      DateTime(2026, 9, 27): 5,
    });
    expect(totals.map((e) => e.value), [3, 0, 0, 0, 0, 0, 5]);
    expect(totals.first.key, "Mon");
  });
}
