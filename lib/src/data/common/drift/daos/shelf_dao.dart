import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

/// A part of the user's library that is shown with a few of its covers.
enum Shelf { collected, read, unread, unrated, wishlist, favorites, subscribed }

/// A few covers for each part of the library, newest first. Each series has a
/// turn before any has a second one, so a shelf shows some variety.
class ShelfDao extends DatabaseAccessor<AppDatabase> {
  ShelfDao(super.db);

  static const maxCovers = 6;

  Stream<List<String>> watchCovers(Shelf shelf) {
    final db = attachedDatabase;
    return customSelect(
      "SELECT url FROM (SELECT url, changed, ROW_NUMBER() OVER "
      "(PARTITION BY series ORDER BY changed DESC) AS turn "
      "FROM (${_sql(shelf)})) ORDER BY turn, changed DESC LIMIT $maxCovers",
      readsFrom: switch (shelf) {
        Shelf.wishlist => {db.wishlistItems, db.metronIssues},
        Shelf.favorites => {db.favoriteIssues, db.metronIssues},
        Shelf.subscribed => {db.seriesSubscriptions, db.metronIssues},
        _ => {db.libraryItems, db.metronIssues},
      },
    ).watch().map((rows) => [for (final row in rows) row.read<String>("url")]);
  }

  static String _sql(Shelf shelf) => switch (shelf) {
    Shelf.collected => _library("l.ownership_status = 'owned'"),
    Shelf.read => _library("l.is_read"),
    Shelf.unread => _library("l.ownership_status = 'owned' AND NOT l.is_read"),
    Shelf.unrated => _library("l.is_read AND COALESCE(l.rating, 0) <= 0"),
    Shelf.wishlist =>
      """
      SELECT COALESCE(NULLIF(w.image_url, ''), i.image_url) AS url,
        w.created_at AS changed, w.series_id AS series
      FROM wishlist_items w
      LEFT JOIN metron_issues i ON i.id = w.issue_id
      WHERE w.deleted_at IS NULL
        AND COALESCE(NULLIF(w.image_url, ''), i.image_url, '') <> ''
      """,
    Shelf.favorites =>
      """
      SELECT i.image_url AS url, f.created_at AS changed,
        COALESCE(i.series_id, -i.id) AS series
      FROM favorite_issues f
      JOIN metron_issues i ON i.id = f.metron_issue_id
      WHERE COALESCE(i.image_url, '') <> ''
      """,
    // One for each series, as the shelf is about those. A bare column beside
    // MAX comes from the row that has the maximum.
    Shelf.subscribed =>
      """
      SELECT i.image_url AS url, MAX(i.cover_date) AS changed,
        s.metron_series_id AS series
      FROM series_subscriptions s
      JOIN metron_issues i ON i.series_id = s.metron_series_id
      WHERE s.is_active AND s.deleted_at IS NULL
        AND COALESCE(i.image_url, '') <> ''
      GROUP BY s.metron_series_id
      """,
  };

  static String _library(String where) =>
      """
      SELECT i.image_url AS url, l.updated_at AS changed,
        l.metron_series_id AS series
      FROM library_items l
      JOIN metron_issues i ON i.id = l.metron_issue_id
      WHERE l.deleted_at IS NULL AND $where
        AND COALESCE(i.image_url, '') <> ''
      """;
}
