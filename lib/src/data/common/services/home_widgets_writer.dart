import "dart:convert";
import "dart:io";

import "package:crypto/crypto.dart";
import "package:flutter/painting.dart" show Color;
import "package:flutter_cache_manager/flutter_cache_manager.dart";
import "package:path_provider/path_provider.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/data/collection/analytics/period_stats_engine.dart";
import "package:takion/src/data/common/drift/daos/pull_list_dao.dart";
import "package:takion/src/data/common/drift/database.dart";

typedef HomeWidgetColors = ({
  Color surface,
  Color text,
  Color quietText,
  Color accent,
  Color onAccent,
  Color empty,
  Color blank,
  Color onBlank,
});

/// Writes what the widgets on the phone's home screen show, for the Kotlin
/// side (`HomeWidgets.kt`) to read. Only uses what is stored, and runs without
/// the app's screens, so it works after a background sync too.
class HomeWidgetsWriter {
  HomeWidgetsWriter(
    this._db, {
    Future<Directory> Function()? folder,
    Future<File> Function(String url)? fetchCover,
  }) : _folder = folder ?? _defaultFolder,
       _fetchCover = fetchCover ?? DefaultCacheManager().getSingleFile;

  /// As many as a large widget shows.
  static const _pullsPerWeek = 40;

  /// Widgets move on to the next week by themselves.
  static const _weeks = 4;

  final AppDatabase _db;
  final Future<Directory> Function() _folder;
  final Future<File> Function(String url) _fetchCover;

  /// Covers Metron does not have. Asking again and again gets users banned.
  final _missing = <String>{};

  static Future<Directory> _defaultFolder() async =>
      Directory("${(await getApplicationSupportDirectory()).path}/widgets");

  /// Whether anything is different from what was there.
  Future<bool> write({DateTime? now}) async {
    final today = now ?? DateTime.now();
    final folder = await _folder();
    final covers = Directory("${folder.path}/covers");
    await covers.create(recursive: true);
    final used = <String>{};

    Future<Map<String, Object?>> describe(
      StoredComic comic, {
      bool hasCover = true,
    }) async => {
      "id": comic.issueId,
      "series": comic.seriesName,
      "number": comic.number,
      "cover": hasCover ? await _cover(comic.imageUrl, covers, used) : null,
    };

    final weeks = <Map<String, Object?>>[];
    for (var i = 0; i < _weeks; i++) {
      final sunday = DateTime(
        today.year,
        today.month,
        today.day - today.weekday % 7 + i * 7,
      );
      final pulls = await _db.pullListDao.getPullsInWeekOf(sunday);
      weeks.add({
        "from": _date(sunday),
        "count": pulls.length,
        "pulls": [
          for (final pull in pulls.take(_pullsPerWeek))
            // Covers of later weeks come with a later update.
            await describe(pull, hasCover: i < 2),
        ],
      });
    }
    final next = await _nextToRead();
    final reads = await PeriodStatsEngine(_db).loadReadsPerDay();
    final lastRead = reads.keys.fold<DateTime?>(
      null,
      (last, day) => last == null || day.isAfter(last) ? day : last,
    );
    var streak = 0;
    if (lastRead != null) {
      DateTime before(int days) =>
          DateTime(lastRead.year, lastRead.month, lastRead.day - days);
      while ((reads[before(streak)] ?? 0) > 0) {
        streak++;
      }
    }

    final isChanged = await _replace(
      File("${folder.path}/data.json"),
      jsonEncode({
        "weeks": weeks,
        "next": next == null ? null : await describe(next),
        "lastRead": lastRead == null ? null : _date(lastRead),
        "streak": streak,
        "reads": {
          // As far back as the calendar goes, in the app too.
          for (final MapEntry(key: day, value: count) in reads.entries)
            if (!day.isBefore(DateTime(today.year - 1, today.month)))
              _date(day): count,
        },
      }),
    );
    await for (final file in covers.list()) {
      if (!used.contains(file.path)) await file.delete();
    }
    return isChanged;
  }

  /// The colors of the app, for when the phone is light and when it is dark.
  Future<bool> writeColors({
    required HomeWidgetColors day,
    required HomeWidgetColors night,
  }) async {
    final folder = await _folder();
    await folder.create(recursive: true);
    Map<String, int> describe(HomeWidgetColors colors) => {
      "surface": colors.surface.toARGB32(),
      "text": colors.text.toARGB32(),
      "quietText": colors.quietText.toARGB32(),
      "accent": colors.accent.toARGB32(),
      "onAccent": colors.onAccent.toARGB32(),
      "empty": colors.empty.toARGB32(),
      "blank": colors.blank.toARGB32(),
      "onBlank": colors.onBlank.toARGB32(),
    };
    return _replace(
      File("${folder.path}/colors.json"),
      jsonEncode({"day": describe(day), "night": describe(night)}),
    );
  }

  /// The first stored comic after the last one read, of the series that was
  /// read most recently. The same as at the top of Home, without its requests.
  Future<StoredComic?> _nextToRead() async {
    final row = await _db.customSelect("""
      WITH last_read AS (
        SELECT li.metron_series_id AS series_id,
               CAST(mi.number AS REAL) AS number,
               MAX(li.ownership_status = 'owned') OVER (
                 PARTITION BY li.metron_series_id
               ) AS is_collected,
               COALESCE(li.first_read_at, li.updated_at) AS read_at,
               ROW_NUMBER() OVER (
                 PARTITION BY li.metron_series_id
                 ORDER BY COALESCE(li.first_read_at, li.updated_at) DESC
               ) AS place
        FROM library_items li
        JOIN metron_issues mi ON mi.id = li.metron_issue_id
        WHERE li.deleted_at IS NULL AND li.is_read = 1
      )
      SELECT n.id AS issue_id, n.number AS number, n.image_url AS image_url,
             s.name AS series_name
      FROM last_read l
      JOIN metron_issues n ON n.id = (
        SELECT c.id FROM metron_issues c
        WHERE c.series_id = l.series_id
          AND CAST(c.number AS REAL) > l.number
          AND NOT EXISTS (
            SELECT 1 FROM library_items r
            WHERE r.metron_issue_id = c.id AND r.is_read = 1
              AND r.deleted_at IS NULL
          )
        ORDER BY CAST(c.number AS REAL), c.store_date LIMIT 1
      )
      LEFT JOIN metron_series s ON s.id = l.series_id
      WHERE l.place = 1 AND l.is_collected = 1
      ORDER BY l.read_at DESC LIMIT 1
      """).getSingleOrNull();
    return row == null ? null : StoredComic.fromRow(row);
  }

  /// A copy of a cover that stays when the app's picture cache is cleared.
  Future<String?> _cover(
    String? url,
    Directory folder,
    Set<String> used,
  ) async {
    if (url == null || url.trim().isEmpty) return null;
    final file = File("${folder.path}/${sha1.convert(utf8.encode(url))}");
    used.add(file.path);
    if (await file.exists()) return file.path;
    if (_missing.contains(url)) return null;
    try {
      await (await _fetchCover(url)).copy(file.path);
      return file.path;
    } on HttpExceptionWithStatus {
      _missing.add(url);
      return null;
    } catch (error) {
      AppLogger.debug("No cover for a widget", error: error);
      return null;
    }
  }

  /// In one step, as a widget can read it at any time.
  Future<bool> _replace(File file, String text) async {
    if (await file.exists() && await file.readAsString() == text) return false;
    final draft = File("${file.path}.new");
    await draft.writeAsString(text, flush: true);
    await draft.rename(file.path);
    return true;
  }

  static String _date(DateTime day) => day.toIso8601String().substring(0, 10);
}
