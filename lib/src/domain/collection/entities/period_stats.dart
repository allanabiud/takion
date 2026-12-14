import "package:takion/src/domain/collection/entities/collection_analytics.dart";

/// A range of local calendar days, with the range it is compared against.
/// Both ends are null when it covers everything.
class StatsPeriod {
  const StatsPeriod.allTime()
    : from = null,
      to = null,
      previousFrom = null,
      previousTo = null;

  const StatsPeriod._({
    required DateTime this.from,
    required DateTime this.to,
    required DateTime this.previousFrom,
    required DateTime this.previousTo,
  });

  /// The week containing [now], starting on Monday.
  factory StatsPeriod.week(DateTime now) {
    final start = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    return StatsPeriod._soFar(
      now: now,
      from: start,
      to: _addDays(start, 7),
      previousFrom: _addDays(start, -7),
    );
  }

  factory StatsPeriod.month(DateTime now) => StatsPeriod._soFar(
    now: now,
    from: DateTime(now.year, now.month),
    to: DateTime(now.year, now.month + 1),
    previousFrom: DateTime(now.year, now.month - 1),
  );

  factory StatsPeriod.year(DateTime now) => StatsPeriod._soFar(
    now: now,
    from: DateTime(now.year),
    to: DateTime(now.year + 1),
    previousFrom: DateTime(now.year - 1),
  );

  /// Compares with the same number of days of the previous period, so that a
  /// month that has just started is not measured against a whole one.
  factory StatsPeriod._soFar({
    required DateTime now,
    required DateTime from,
    required DateTime to,
    required DateTime previousFrom,
  }) {
    final elapsed = _daysBetween(from, now) + 1;
    final previousTo = _addDays(previousFrom, elapsed);
    return StatsPeriod._(
      from: from,
      to: to,
      previousFrom: previousFrom,
      previousTo: previousTo.isAfter(from) ? from : previousTo,
    );
  }

  final DateTime? from;

  /// Exclusive.
  final DateTime? to;
  final DateTime? previousFrom;

  /// Exclusive.
  final DateTime? previousTo;

  bool contains(DateTime day) => _within(day, from, to);

  bool previousContains(DateTime day) =>
      previousFrom != null && _within(day, previousFrom, previousTo);

  static bool _within(DateTime day, DateTime? from, DateTime? to) =>
      (from == null || !day.isBefore(from)) && (to == null || day.isBefore(to));

  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  static int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// The publishers, series, characters and creators that appear most.
class PeriodRankings {
  const PeriodRankings({
    this.publishers = const [],
    this.series = const [],
    this.characters = const [],
    this.creators = const [],
  });

  final List<RankedEntity> publishers;
  final List<RankedEntity> series;
  final List<RankedEntity> characters;
  final List<RankedEntity> creators;
}

class RecentRead {
  const RecentRead({
    required this.issueId,
    required this.seriesId,
    required this.seriesName,
    required this.issueNumber,
    required this.isOwned,
    this.seriesVolume,
    this.seriesYearBegan,
    this.imageUrl,
    this.coverDate,
    this.storeDate,
    this.rating,
  });

  final int issueId;
  final int seriesId;
  final String seriesName;
  final String issueNumber;
  final bool isOwned;
  final int? seriesVolume;
  final int? seriesYearBegan;
  final String? imageUrl;
  final DateTime? coverDate;
  final DateTime? storeDate;
  final int? rating;
}

/// What was read in a period. Reading a comic again on another day counts as
/// another read.
class ReadingPeriodStats {
  const ReadingPeriodStats({
    required this.reads,
    required this.previousReads,
    required this.activeDays,
    required this.previousActiveDays,
    required this.bestStreak,
    required this.currentStreak,
    required this.longestStreak,
    required this.seriesRead,
    required this.rereads,
    required this.ratings,
    required this.readsPerDay,
    required this.rankings,
    required this.recent,
  });

  /// Includes comics read on an unknown date when the period is all time.
  final int reads;
  final int? previousReads;
  final int activeDays;
  final int? previousActiveDays;

  /// Longest run of reading days inside the period.
  final int bestStreak;

  /// Streaks regardless of period.
  final int currentStreak;
  final int longestStreak;
  final int seriesRead;
  final int rereads;

  /// Number of comics read in the period per star rating.
  final Map<int, int> ratings;

  /// Reads in the period by local day, ascending.
  final Map<DateTime, int> readsPerDay;
  final PeriodRankings rankings;
  final List<RecentRead> recent;

  double? get averageRating {
    final count = ratings.values.fold(0, (sum, value) => sum + value);
    if (count == 0) return null;
    final total = ratings.entries.fold(0, (sum, e) => sum + e.key * e.value);
    return total / count;
  }
}

/// What was added to the collection in a period.
class CollectionPeriodStats {
  const CollectionPeriodStats({
    required this.added,
    required this.previousAdded,
    required this.value,
    required this.previousValue,
    required this.newSeries,
    required this.pulls,
    required this.addedPerDay,
    required this.rankings,
  });

  final int added;
  final int? previousAdded;

  /// Price paid, or cover price where that is not known.
  final double value;
  final double? previousValue;

  /// Series whose first owned comic was added in the period.
  final int newSeries;

  /// Pull list comics released in the period.
  final int pulls;

  /// Comics added in the period by local day, ascending.
  final Map<DateTime, int> addedPerDay;
  final PeriodRankings rankings;
}
