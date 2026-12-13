/// Result types for the local SQL analytics aggregations (streaks, velocity,
/// rankings, spend time series, and reading-goal progress).
library;

/// A catalog entity ranked by how many collected/read issues reference it.
class RankedEntity {
  const RankedEntity({
    required this.id,
    required this.name,
    required this.count,
  });

  final int id;
  final String name;

  /// Number of distinct issues (owned or read) referencing this entity.
  final int count;
}

/// Bucket granularity for [SpendTimeSeriesPoint] series.
enum SpendBucket { day, month }

/// Progress of a ("monthly" or "yearly") reading challenge for the period
/// window containing "now", counted over `first_read_at`.
class ReadingGoalProgress {
  const ReadingGoalProgress({
    required this.target,
    required this.period,
    required this.from,
    required this.to,
    required this.readCount,
    required this.percentComplete,
    required this.achieved,
  });

  final int target;

  /// "monthly" or "yearly".
  final String period;

  /// Inclusive window start (UTC).
  final DateTime from;

  /// Exclusive window end (UTC).
  final DateTime to;

  final int readCount;

  /// `readCount / target`, unclamped; 0 when the target is not positive.
  final double percentComplete;

  final bool achieved;
}
