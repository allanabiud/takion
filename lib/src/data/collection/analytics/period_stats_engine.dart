import "dart:convert";

import "package:drift/drift.dart";
import "package:takion/src/data/collection/analytics/reads_sql.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/collection/entities/period_stats.dart";

/// Statistics for the library pages, limited to a [StatsPeriod]. Counting and
/// filtering happen in SQL, and at most one row per day reaches Dart.
class PeriodStatsEngine {
  PeriodStatsEngine(this._db);

  final AppDatabase _db;

  static const _rankingLimit = 100;
  static const _recentLimit = 9;

  late final Set<ResultSetImplementation> readingTables = {
    _db.libraryItems,
    _db.libraryReadLogs,
    ..._catalogTables,
  };

  late final Set<ResultSetImplementation> collectionTables = {
    _db.libraryItems,
    _db.pullListEntries,
    ..._catalogTables,
  };

  late final Set<ResultSetImplementation> _catalogTables = {
    _db.metronIssues,
    _db.metronSeries,
    _db.metronPublishers,
    _db.metronCharacters,
    _db.metronCreators,
    _db.issueCharacters,
    _db.issueCreators,
  };

  // ---------------------------------------------------------------------------
  // Reading
  // ---------------------------------------------------------------------------

  static final String _readsPerDaySql =
      "WITH $readsCte "
      "SELECT day, COUNT(*) AS cnt FROM reads GROUP BY day ORDER BY day";

  /// Everything that needs the list of reads, which is costly to put together,
  /// in one row. Lists are JSON arrays.
  static final String _readOverviewSql =
      """
    WITH $readsCte,
    per_day AS (SELECT day, COUNT(*) AS cnt FROM reads GROUP BY day),
    in_period AS MATERIALIZED (
      SELECT * FROM (
        SELECT item_id, day, read_at,
               ROW_NUMBER() OVER (PARTITION BY item_id ORDER BY day) AS nth
        FROM reads
      )
      WHERE ${_inPeriod("day")}
    ),
    latest AS (
      SELECT item_id, MAX(day) AS day, MAX(read_at) AS read_at
      FROM in_period
      WHERE day IS NOT NULL
      GROUP BY item_id
      ORDER BY 2 DESC, 3 DESC
      LIMIT ?3
    )
    SELECT
      (SELECT json_group_array(json_array(day, cnt)) FROM per_day) AS per_day,
      (SELECT json_group_array(item_id) FROM latest) AS recent_ids,
      (SELECT json_group_array(DISTINCT issue_id) FROM read_items
        WHERE id IN (SELECT item_id FROM in_period)) AS issue_ids,
      (SELECT COUNT(DISTINCT NULLIF(series_id, 0)) FROM read_items
        WHERE id IN (SELECT item_id FROM in_period)) AS series,
      (SELECT COUNT(*) FROM in_period WHERE nth > 1) AS rereads
  """;

  static const _ratingsSql = """
    SELECT rating, COUNT(*) AS cnt
    FROM json_each(?1) x JOIN library_items li ON li.metron_issue_id = x.value
    WHERE li.deleted_at IS NULL AND rating BETWEEN 1 AND 5
    GROUP BY rating
  """;

  static const _recentSql = """
    SELECT li.metron_issue_id AS issue_id, li.rating,
           li.ownership_status = 'owned' AS is_owned,
           COALESCE(ms.id, li.metron_series_id) AS series_id,
           ms.name AS series_name, ms.volume, ms.year_began, mi.number,
           mi.image_url, mi.cover_date, mi.store_date
    FROM json_each(?1) x
    JOIN library_items li ON li.id = x.value
    LEFT JOIN metron_issues mi ON mi.id = li.metron_issue_id
    LEFT JOIN metron_series ms
      ON ms.id = COALESCE(NULLIF(li.metron_series_id, 0), mi.series_id)
    ORDER BY x.key
  """;

  /// Reads for each local day, leaving out those on an unknown date.
  Future<Map<DateTime, int>> loadReadsPerDay() async {
    final rows = await _db.customSelect(_readsPerDaySql).get();
    return {
      for (final row in rows)
        ?DateTime.tryParse(row.read<String?>("day") ?? ""): row.read<int>(
          "cnt",
        ),
    };
  }

  Future<ReadingPeriodStats> loadReadingStats(
    StatsPeriod period, {
    required DateTime now,
  }) async {
    final overview = await _db
        .customSelect(
          _readOverviewSql,
          variables: [..._bounds(period), const Variable(_recentLimit)],
        )
        .getSingle();
    final issueIds = overview.read<String>("issue_ids");
    final ratings = await _db
        .customSelect(_ratingsSql, variables: [Variable(issueIds)])
        .get();
    final recent = await _db
        .customSelect(
          _recentSql,
          variables: [Variable(overview.read<String>("recent_ids"))],
        )
        .get();

    final perDay = _parsePerDay(overview);
    final knownDays = <DateTime>[];
    final inPeriod = <DateTime, int>{};
    var reads = 0;
    var previousReads = 0;
    var previousDays = 0;
    for (final (day, values) in perDay) {
      final count = values[0].toInt();
      if (day == null) {
        if (period.from == null) reads += count;
        continue;
      }
      knownDays.add(day);
      if (period.contains(day)) {
        inPeriod[day] = count;
        reads += count;
      } else if (period.previousContains(day)) {
        previousReads += count;
        previousDays++;
      }
    }

    final allStreaks = _streaks(knownDays, now: now);
    final hasPrevious = period.previousFrom != null;
    return ReadingPeriodStats(
      reads: reads,
      previousReads: hasPrevious ? previousReads : null,
      activeDays: inPeriod.length,
      previousActiveDays: hasPrevious ? previousDays : null,
      bestStreak: _streaks(inPeriod.keys, now: now).longest,
      currentStreak: allStreaks.current,
      longestStreak: allStreaks.longest,
      seriesRead: overview.read<int>("series"),
      rereads: overview.read<int>("rereads"),
      ratings: {
        for (final row in ratings)
          row.read<int>("rating"): row.read<int>("cnt"),
      },
      readsPerDay: inPeriod,
      rankings: await _loadRankings(issueIds),
      recent: recent.map(_toRecentRead).toList(),
    );
  }

  /// Reads `per_day`, an array of `[day, value, ...]`, in order of day. The day
  /// is null where it is not known.
  static List<(DateTime?, List<num>)> _parsePerDay(QueryRow row) {
    final days = [
      for (final entry in jsonDecode(row.read<String>("per_day")) as List)
        if (entry case [final String? day, ...final values])
          (DateTime.tryParse(day ?? ""), values.cast<num>()),
    ];
    final unknown = DateTime(0);
    return days..sort((a, b) => (a.$1 ?? unknown).compareTo(b.$1 ?? unknown));
  }

  /// Runs of consecutive days. A run is current until the end of the day after
  /// its last one.
  static ({int current, int longest}) _streaks(
    Iterable<DateTime> ascendingDays, {
    required DateTime now,
  }) {
    var longest = 0;
    var run = 0;
    DateTime? last;
    for (final day in ascendingDays) {
      final follows =
          last != null && DateTime(last.year, last.month, last.day + 1) == day;
      run = follows ? run + 1 : 1;
      if (run > longest) longest = run;
      last = day;
    }
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final isCurrent = last != null && !last.isBefore(yesterday);
    return (current: isCurrent ? run : 0, longest: longest);
  }

  static RecentRead _toRecentRead(QueryRow row) {
    DateTime? date(String column) =>
        DateTime.tryParse(row.read<String?>(column) ?? "");
    return RecentRead(
      issueId: row.read<int>("issue_id"),
      seriesId: row.read<int>("series_id"),
      seriesName: row.read<String?>("series_name") ?? "",
      issueNumber: row.read<String?>("number") ?? "",
      isOwned: row.read<bool>("is_owned"),
      seriesVolume: row.read<int?>("volume"),
      seriesYearBegan: row.read<int?>("year_began"),
      imageUrl: row.read<String?>("image_url"),
      coverDate: date("cover_date"),
      storeDate: date("store_date"),
      rating: row.read<int?>("rating"),
    );
  }

  // ---------------------------------------------------------------------------
  // Collection
  // ---------------------------------------------------------------------------

  /// `day` is when the comic was added, as far as that is known.
  static final String _addedCte =
      """
    added AS MATERIALIZED (
      SELECT li.metron_issue_id AS issue_id, li.metron_series_id AS series_id,
             li.quantity_owned
               * COALESCE(li.price_paid, CAST(mi.price AS REAL), 0) AS value,
             ${localDaySql("COALESCE(li.acquired_on, li.purchase_date, "
      "li.created_at)")} AS day
      FROM library_items li
      LEFT JOIN metron_issues mi ON mi.id = li.metron_issue_id
      WHERE li.deleted_at IS NULL AND li.ownership_status = 'owned'
    )
  """;

  static final String _addedOverviewSql =
      """
    WITH $_addedCte,
    per_day AS (
      SELECT day, COUNT(*) AS cnt, SUM(value) AS value FROM added GROUP BY day
    ),
    started AS (
      SELECT MIN(day) AS day FROM added WHERE series_id > 0 GROUP BY series_id
    )
    SELECT
      (SELECT json_group_array(json_array(day, cnt, value)) FROM per_day)
        AS per_day,
      (SELECT json_group_array(DISTINCT issue_id) FROM added
        WHERE ${_inPeriod("day")}) AS issue_ids,
      (SELECT COUNT(*) FROM started WHERE ${_inPeriod("day")}) AS new_series
  """;

  Future<CollectionPeriodStats> loadCollectionStats(StatsPeriod period) async {
    final overview = await _db
        .customSelect(_addedOverviewSql, variables: _bounds(period))
        .getSingle();

    final perDay = <DateTime, int>{};
    var added = 0;
    var value = 0.0;
    var previousAdded = 0;
    var previousValue = 0.0;
    for (final (day, values) in _parsePerDay(overview)) {
      final count = values[0].toInt();
      final amount = values[1].toDouble();
      if (day == null ? period.from == null : period.contains(day)) {
        if (day != null) perDay[day] = count;
        added += count;
        value += amount;
      } else if (day != null && period.previousContains(day)) {
        previousAdded += count;
        previousValue += amount;
      }
    }

    final hasPrevious = period.previousFrom != null;
    return CollectionPeriodStats(
      added: added,
      previousAdded: hasPrevious ? previousAdded : null,
      value: value,
      previousValue: hasPrevious ? previousValue : null,
      newSeries: overview.read<int>("new_series"),
      pulls: await _countPulls(period),
      addedPerDay: perDay,
      rankings: await _loadRankings(overview.read<String>("issue_ids")),
    );
  }

  Future<int> _countPulls(StatsPeriod period) async {
    final pulls = _db.pullListEntries;
    final count = countAll();
    final query = _db.selectOnly(pulls)..addColumns([count]);
    final StatsPeriod(:from, :to) = period;
    if (from != null && to != null) {
      query.where(
        pulls.releaseDate.isBiggerOrEqualValue(from) &
            pulls.releaseDate.isSmallerThanValue(to),
      );
    }
    return (await query.getSingle()).read(count) ?? 0;
  }

  // ---------------------------------------------------------------------------
  // Rankings
  // ---------------------------------------------------------------------------

  static const _seriesJoin = """
    JOIN metron_issues mi ON mi.id = x.value
    JOIN library_items li ON li.metron_issue_id = x.value
    JOIN metron_series ms
      ON ms.id = COALESCE(NULLIF(li.metron_series_id, 0), mi.series_id)
  """;

  /// Ranks what the issues in [issueIds], a JSON array, have in common.
  Future<PeriodRankings> _loadRankings(String issueIds) async {
    Future<List<RankedEntity>> rank(String entity, String joins) async {
      final rows = await _db
          .customSelect(
            "SELECT $entity.id AS id, $entity.name AS name, "
            "COUNT(DISTINCT x.value) AS cnt "
            "FROM json_each(?1) x $joins "
            "GROUP BY $entity.id ORDER BY cnt DESC, $entity.name LIMIT ?2",
            variables: [Variable(issueIds), const Variable(_rankingLimit)],
          )
          .get();
      return [
        for (final row in rows)
          RankedEntity(
            id: row.read<int>("id"),
            name: row.read<String>("name"),
            count: row.read<int>("cnt"),
          ),
      ];
    }

    return PeriodRankings(
      publishers: await rank(
        "mp",
        "$_seriesJoin JOIN metron_publishers mp "
            "ON mp.id = COALESCE(mi.publisher_id, ms.publisher_id)",
      ),
      series: await rank("ms", _seriesJoin),
      characters: await rank(
        "c",
        "JOIN issue_characters ic ON ic.issue_id = x.value "
            "JOIN metron_characters c ON c.id = ic.character_id",
      ),
      creators: await rank(
        "c",
        "JOIN issue_creators ic ON ic.issue_id = x.value "
            "JOIN metron_creators c ON c.id = ic.creator_id",
      ),
    );
  }

  /// Matches [column] against the bounds in [_bounds].
  static String _inPeriod(String column) =>
      "(?1 IS NULL OR ($column >= ?1 AND $column < ?2))";

  static List<Variable> _bounds(StatsPeriod period) => [
    Variable<String>(period.from == null ? null : dayKey(period.from!)),
    Variable<String>(period.to == null ? null : dayKey(period.to!)),
  ];
}
