import "package:drift/drift.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/data/common/drift/database.dart";

/// Removes stored answers from Metron that nobody has needed for a while, so
/// that the app does not grow forever.
///
/// Nothing of the user's is touched, and neither are the details of comics and
/// series they keep, which have to be there without a connection.
class StorageCleanup {
  const StorageCleanup(this._db);

  static const _interval = Duration(days: 1);
  static const _keepDetails = Duration(days: 30);

  /// A list costs a request to get back and little space to keep.
  static const _keepLists = Duration(days: 90);
  static const _keepSentChanges = Duration(days: 7);

  static const _usedIssues =
      "SELECT metron_issue_id FROM library_items "
      "UNION SELECT metron_issue_id FROM pull_list_entries "
      "UNION SELECT issue_id FROM wishlist_items "
      "UNION SELECT metron_issue_id FROM favorite_issues";
  static const _usedSeries =
      "SELECT metron_series_id FROM library_items "
      "UNION SELECT metron_series_id FROM series_subscriptions "
      "UNION SELECT metron_series_id FROM favorite_series";

  final AppDatabase _db;

  /// Cleans up if that has not been done today.
  Future<void> runIfDue({DateTime? now}) async {
    final time = (now ?? DateTime.now()).toUtc();
    final last = DateTime.tryParse(
      await _db.settingsDao.getString(SettingsKeys.storageCleanedAt) ?? "",
    );
    if (last != null && time.difference(last).abs() < _interval) return;
    try {
      await run(now: time);
      await _db.settingsDao.setString(
        SettingsKeys.storageCleanedAt,
        time.toIso8601String(),
      );
    } catch (error) {
      AppLogger.warning("Storage not cleaned up", error: error);
    }
  }

  Future<void> run({required DateTime now}) => _db.transaction(() async {
    final oldDetails = now.subtract(_keepDetails);
    await (_db.delete(_db.remoteCacheEntries)..where(
          (t) =>
              t.lastAccessedAt.isSmallerThanValue(oldDetails) &
              t.fetchedAt.isSmallerThanValue(oldDetails) &
              const CustomExpression<bool>(
                "cache_key NOT IN ("
                "SELECT 'details:issue_details:' || metron_issue_id "
                "FROM ($_usedIssues) "
                "UNION ALL SELECT 'details:series_details:' || "
                "metron_series_id FROM ($_usedSeries))",
              ),
        ))
        .go();

    final oldLists = now.subtract(_keepLists).toIso8601String();
    await (_db.delete(
      _db.pagedQueryCaches,
    )..where((t) => t.cachedAt.isSmallerThanValue(oldLists))).go();
    await _db.customUpdate(
      "DELETE FROM paged_query_items WHERE NOT EXISTS ("
      "SELECT 1 FROM paged_query_caches c "
      "WHERE c.cache_key_prefix = paged_query_items.cache_key_prefix "
      "AND c.page_key = paged_query_items.page_key)",
      updates: {_db.pagedQueryItems},
      updateKind: UpdateKind.delete,
    );

    final sentBefore = now.subtract(_keepSentChanges);
    await (_db.delete(_db.outboxOperations)..where(
          (t) =>
              t.state.equals(OutboxState.done) &
              t.updatedAt.isSmallerThanValue(sentBefore),
        ))
        .go();
    await (_db.delete(_db.syncJobs)..where(
          (t) =>
              t.state.isIn(const ["completed", "failed"]) &
              t.updatedAt.isSmallerThanValue(sentBefore),
        ))
        .go();

    // Earlier versions kept details between the settings.
    await (_db.delete(_db.appSettings)..where(
          (t) =>
              t.key.like("details_cache:%") | t.key.like("details_cache_at:%"),
        ))
        .go();
  });
}
