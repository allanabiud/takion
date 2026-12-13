import "package:drift/drift.dart" show Variable;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";

const _maxMatches = 4;

const _ownedOrRead =
    "li.deleted_at IS NULL AND (li.ownership_status = 'owned' OR li.is_read)";

String _pattern(String query) {
  final escaped = query.trim().replaceAllMapped(
    RegExp(r"[%_\\]"),
    (match) => "\\${match[0]}",
  );
  return "%$escaped%";
}

typedef LibrarySeriesMatch = ({SeriesList series, int ownedCount});

/// Series in the user's library whose name matches. Never asks Metron.
final librarySeriesSearchProvider = FutureProvider.autoDispose
    .family<List<LibrarySeriesMatch>, String>((ref, query) async {
      if (query.trim().isEmpty) return const [];
      final db = ref.watch(driftDatabaseProvider);
      final rows = await db
          .customSelect(
            r"""
            SELECT s.id, s.name, s.volume, s.year_began, s.year_end,
              s.issue_count, s.series_type_name,
              SUM(li.ownership_status = 'owned') AS owned
            FROM library_items li
            JOIN metron_series s ON s.id = li.metron_series_id
            WHERE """
            "$_ownedOrRead"
            r"""
              AND s.name LIKE ?1 ESCAPE '\'
            GROUP BY s.id
            ORDER BY COUNT(*) DESC
            LIMIT ?2
            """,
            variables: [Variable(_pattern(query)), const Variable(_maxMatches)],
          )
          .get();
      return [
        for (final row in rows)
          (
            series: SeriesList(
              id: row.read<int>("id"),
              name: row.read<String>("name"),
              volume: row.readNullable<int>("volume"),
              yearBegan: row.readNullable<int>("year_began"),
              yearEnd: row.readNullable<int>("year_end"),
              issueCount: row.readNullable<int>("issue_count"),
              seriesType: row.readNullable<String>("series_type_name"),
            ),
            ownedCount: row.read<int>("owned"),
          ),
      ];
    });

/// Issues in the user's library that match, by series and number such as
/// "storm 12" or by title. Never asks Metron.
final libraryIssueSearchProvider = FutureProvider.autoDispose
    .family<List<IssueList>, String>((ref, query) async {
      if (query.trim().isEmpty) return const [];
      final db = ref.watch(driftDatabaseProvider);
      final rows = await db
          .customSelect(
            r"""
            SELECT i.id, i.number, i.store_date, i.cover_date, i.image_url,
              s.id AS series_id, s.name AS series_name, s.volume, s.year_began
            FROM library_items li
            JOIN metron_issues i ON i.id = li.metron_issue_id
            JOIN metron_series s ON s.id = li.metron_series_id
            WHERE """
            "$_ownedOrRead"
            r"""
              AND (s.name || ' #' || i.number LIKE ?1 ESCAPE '\'
                OR s.name || ' ' || i.number LIKE ?1 ESCAPE '\'
                OR i.issue_name LIKE ?1 ESCAPE '\')
            ORDER BY COALESCE(i.store_date, i.cover_date) DESC
            LIMIT ?2
            """,
            variables: [Variable(_pattern(query)), const Variable(_maxMatches)],
          )
          .get();
      DateTime? date(String? raw) =>
          raw == null ? null : DateTime.tryParse(raw);
      return [
        for (final row in rows)
          IssueList(
            id: row.read<int>("id"),
            name:
                "${row.read<String>("series_name")} "
                "#${row.read<String>("number")}",
            number: row.read<String>("number"),
            series: Series(
              id: row.read<int>("series_id"),
              name: row.read<String>("series_name"),
              volume: row.readNullable<int>("volume"),
              yearBegan: row.readNullable<int>("year_began"),
            ),
            storeDate: date(row.readNullable<String>("store_date")),
            coverDate: date(row.readNullable<String>("cover_date")),
            image: row.readNullable<String>("image_url"),
            modified: null,
          ),
      ];
    });
