import "package:drift/drift.dart";
import "package:intl/intl.dart";
import "package:takion/src/data/collection/analytics/reads_sql.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/collection/entities/collection_stats.dart";

/// Fast local SQLite aggregations for collection and reading analytics.
///
/// Everything is computed in SQL over `library_items` (reading activity is
/// derived from `first_read_at`), so screens never load per-row data into
/// Dart just to count it. `watch*` variants re-emit whenever the underlying
/// tables change.
///
/// Statistics for a chosen period are in `PeriodStatsEngine`.
class CollectionAnalyticsEngine {
  CollectionAnalyticsEngine(this._db);

  final AppDatabase _db;

  /// 1-based month/day helpers that keep comparisons lexicographic (ISO
  /// date prefixes sort chronologically).
  static String _datePrefix(DateTime time) {
    final u = time.toUtc();
    final month = u.month.toString().padLeft(2, "0");
    final day = u.day.toString().padLeft(2, "0");
    return "${u.year.toString().padLeft(4, "0")}-$month-$day";
  }

  // ---------------------------------------------------------------------------
  // Collection totals
  // ---------------------------------------------------------------------------

  static const String _collectionStatsSql = """
    WITH items AS (
      SELECT li.is_read AS is_read,
             li.ownership_status = 'owned' AS owned,
             li.quantity_owned AS quantity,
             COALESCE(li.rating, 0) AS rating,
             lower(li.format) AS format,
             COALESCE(li.price_paid, CAST(mi.price AS REAL), 0) AS price,
             CAST(substr(COALESCE(mi.cover_date, mi.store_date), 1, 4)
               AS INTEGER) AS year
      FROM library_items li
      LEFT JOIN metron_issues mi ON mi.id = li.metron_issue_id
      WHERE li.deleted_at IS NULL
    )
    SELECT
      COUNT(*) FILTER (WHERE owned) AS total_items,
      COALESCE(SUM(quantity) FILTER (WHERE owned), 0) AS total_quantity,
      COALESCE(SUM(quantity * price) FILTER (WHERE owned), 0.0) AS total_value,
      COUNT(*) FILTER (WHERE is_read) AS read_count,
      COUNT(*) FILTER (WHERE owned AND NOT is_read) AS unread_count,
      COUNT(*) FILTER (WHERE is_read AND rating <= 0) AS unrated_count,
      COUNT(*) FILTER (WHERE owned AND rating > 0) AS rating_count,
      AVG(rating) FILTER (WHERE owned AND rating > 0) AS average_rating,
      MIN(year) FILTER (WHERE owned AND year BETWEEN 1901 AND 2099) AS oldest,
      MAX(year) FILTER (WHERE owned AND year BETWEEN 1901 AND 2099) AS newest,
      COALESCE(SUM(quantity) FILTER (WHERE owned AND format = 'digital'), 0)
        AS digital_count,
      COALESCE(SUM(quantity) FILTER (WHERE owned AND format = 'both'), 0)
        AS both_count,
      (SELECT COUNT(*) FROM wishlist_items WHERE deleted_at IS NULL)
        AS wishlist_count
    FROM items
  """;

  /// Collection totals from local data alone.
  Stream<CollectionStats> watchCollectionStats() {
    final currency = NumberFormat("#,##0.00");
    return _db
        .customSelect(
          _collectionStatsSql,
          readsFrom: {_db.libraryItems, _db.metronIssues, _db.wishlistItems},
        )
        .watchSingle()
        .map((row) {
          final total = row.read<int>("total_quantity");
          final digital = row.read<int>("digital_count");
          final both = row.read<int>("both_count");
          return CollectionStats(
            totalItems: row.read<int>("total_items"),
            totalQuantity: total,
            totalValue: "\$${currency.format(row.read<double>("total_value"))}",
            readCount: row.read<int>("read_count"),
            unreadCount: row.read<int>("unread_count"),
            unratedCount: row.read<int>("unrated_count"),
            ratingCount: row.read<int>("rating_count"),
            averageRating: row.read<double?>("average_rating"),
            coverYearOldest: row.read<int?>("oldest"),
            coverYearNewest: row.read<int?>("newest"),
            wishlistCount: row.read<int>("wishlist_count"),
            byFormat: [
              for (final (format, count) in [
                ("PRINT", total - digital - both),
                ("DIGITAL", digital),
                ("BOTH", both),
              ])
                if (count > 0)
                  CollectionStatsByFormat(bookFormat: format, count: count),
            ],
          );
        });
  }

  // ---------------------------------------------------------------------------
  // Reading velocity
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Monthly reading totals
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Spend time series
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Reading goal progress
  // ---------------------------------------------------------------------------

  /// The window of the period containing [now]: a calendar year for a
  /// "yearly" goal, otherwise the current calendar month.
  ({DateTime from, DateTime to}) _goalWindow(String period, DateTime now) {
    final u = now.toLocal();
    if (period.toLowerCase() == "yearly") {
      return (
        from: DateTime.utc(u.year, 1, 1),
        to: DateTime.utc(u.year + 1, 1, 1),
      );
    }
    return (
      from: DateTime.utc(u.year, u.month, 1),
      to: DateTime.utc(u.year, u.month + 1, 1),
    );
  }

  static final String _goalCountSql =
      "WITH $readsCte "
      "SELECT COUNT(*) AS cnt FROM reads WHERE day >= ? AND day < ?";

  Selectable<QueryRow> _goalCountQuery(String period, DateTime now) {
    final window = _goalWindow(period, now);
    return _db.customSelect(
      _goalCountSql,
      variables: [
        Variable.withString(_datePrefix(window.from)),
        Variable.withString(_datePrefix(window.to)),
      ],
      readsFrom: {_db.libraryItems, _db.libraryReadLogs},
    );
  }

  ReadingGoalProgress _goalProgress(
    int target,
    String period,
    DateTime now,
    int readCount,
  ) {
    final window = _goalWindow(period, now);
    return ReadingGoalProgress(
      target: target,
      period: period,
      from: window.from,
      to: window.to,
      readCount: readCount,
      percentComplete: target > 0 ? readCount / target : 0.0,
      achieved: target > 0 && readCount >= target,
    );
  }

  /// Reactive variant of [getReadingGoalProgress]; re-emits whenever
  /// something is read.
  Stream<ReadingGoalProgress> watchReadingGoalProgress({
    required int target,
    required String period,
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    return _goalCountQuery(period, effectiveNow).watch().map(
      (rows) => _goalProgress(
        target,
        period,
        effectiveNow,
        rows.first.read<int>("cnt"),
      ),
    );
  }
}
