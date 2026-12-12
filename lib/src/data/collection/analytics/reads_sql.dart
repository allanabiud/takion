/// The local calendar day of a stored date, as `YYYY-MM-DD`.
///
/// Dates are stored both with a UTC offset and as plain local time, and only
/// the former need converting.
String localDaySql(String column) =>
    "CASE WHEN $column LIKE '%Z' OR substr($column, 20) GLOB '*[+-]*' "
    "THEN date($column, 'localtime') ELSE substr($column, 1, 10) END";

/// Common table expressions every reading statistic is based on.
///
/// `reads` has a row for each day a comic was read. The same session can be
/// recorded on this device and by Metron or a backup, so a comic counts once
/// a day. Comics without sessions fall back to the date they were first read,
/// and `day` is null if that is not known either.
final String readsCte =
    """
  read_items AS MATERIALIZED (
    SELECT id, metron_issue_id AS issue_id, metron_series_id AS series_id,
           rating, ownership_status, first_read_at
    FROM library_items
    WHERE deleted_at IS NULL AND is_read = 1
  ),
  reads AS MATERIALIZED (
    SELECT item_id, day, MAX(read_at) AS read_at
    FROM (
      SELECT i.id AS item_id, l.read_at AS read_at,
             ${localDaySql("l.read_at")} AS day
      FROM library_read_logs l
      JOIN read_items i ON i.id = l.collection_item_id
      UNION ALL
      SELECT i.id, i.first_read_at, ${localDaySql("i.first_read_at")}
      FROM read_items i
      WHERE NOT EXISTS (
        SELECT 1 FROM library_read_logs l WHERE l.collection_item_id = i.id
      )
    )
    GROUP BY item_id, day
  )
""";

/// `YYYY-MM-DD`, which sorts by date.
String dayKey(DateTime day) =>
    "${day.year.toString().padLeft(4, "0")}-"
    "${day.month.toString().padLeft(2, "0")}-"
    "${day.day.toString().padLeft(2, "0")}";
