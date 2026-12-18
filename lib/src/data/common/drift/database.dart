/// Local Drift database: user state (library, pulls, activity), normalized
/// Metron catalog metadata, junction tables, and API/image cache.
library;

import "dart:convert";
import "dart:io";

import "package:takion/src/core/sync/outbox/queue_unsent_library.dart";
import "package:takion/src/domain/common/series_format.dart";
import "package:drift/drift.dart";
import "package:drift/native.dart";
import "package:path_provider/path_provider.dart";

import "package:takion/src/data/common/drift/tables.dart";

import "daos/library_item_dao.dart";
import "daos/read_log_dao.dart";
import "daos/pull_list_dao.dart";
import "daos/subscription_dao.dart";
import "daos/activity_dao.dart";
import "daos/reading_list_dao.dart";
import "daos/favorite_dao.dart";
import "daos/settings_dao.dart";
import "daos/shelf_dao.dart";
import "daos/series_name_dao.dart";
import "daos/sync_meta_dao.dart";
import "daos/metron_entity_dao.dart";
import "daos/junction_dao.dart";
import "daos/wishlist_dao.dart";
import "daos/outbox_dao.dart";
import "daos/sync_cursor_dao.dart";
import "daos/sync_job_dao.dart";
import "daos/sync_lease_dao.dart";
import "daos/remote_cache_dao.dart";
import "daos/sync_conflict_dao.dart";

export "package:takion/src/data/common/drift/tables.dart";

part "database.g.dart";

@DriftDatabase(
  tables: [
    LibraryItems,
    LibraryReadLogs,
    PullListEntries,
    SeriesSubscriptions,
    ActivityEvents,
    ReadingLists,
    ReadingListItems,
    FavoriteSeries,
    FavoriteIssues,
    FavoriteCharacters,
    FavoriteCreators,
    FavoriteReadingLists,
    MetronIssues,
    MetronSeries,
    MetronCreators,
    MetronCharacters,
    MetronArcs,
    MetronTeams,
    MetronUniverses,
    MetronPublishers,
    MetronImprints,
    MetronReadingLists,
    IssueCreators,
    IssueCharacters,
    IssueArcs,
    IssueTeams,
    IssueUniverses,
    IssueImprints,
    SeriesArcs,
    SeriesTeams,
    SeriesUniverses,
    AssociatedSeries,
    CharacterCreators,
    CharacterTeams,
    CharacterUniverses,
    CreatorTeams,
    TeamUniverses,
    MetronReadingListItems,
    AppSettings,
    SeriesNameIndex,
    SyncMeta,
    OfflineWriteQueue,
    WishlistItems,
    PagedQueryCaches,
    PagedQueryItems,
    OutboxOperations,
    SyncCursors,
    SyncJobs,
    SyncLeases,
    RemoteCacheEntries,
    SyncConflicts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  late final LibraryItemDao libraryItemDao = LibraryItemDao(this);
  late final ShelfDao shelfDao = ShelfDao(this);
  late final ReadLogDao readLogDao = ReadLogDao(this);
  late final PullListDao pullListDao = PullListDao(this);
  late final SubscriptionDao subscriptionDao = SubscriptionDao(this);
  late final ActivityDao activityDao = ActivityDao(this);
  late final ReadingListDao readingListDao = ReadingListDao(this);
  late final FavoriteDao favoriteDao = FavoriteDao(this);
  late final SettingsDao settingsDao = SettingsDao(this);
  late final SeriesNameDao seriesNameDao = SeriesNameDao(this);
  late final SyncMetaDao syncMetaDao = SyncMetaDao(this);
  late final MetronEntityDao metronEntityDao = MetronEntityDao(this);
  late final JunctionDao junctionDao = JunctionDao(this);
  late final WishlistDao wishlistDao = WishlistDao(this);
  late final OutboxDao outboxDao = OutboxDao(this);
  late final SyncCursorDao syncCursorDao = SyncCursorDao(this);
  late final SyncJobDao syncJobDao = SyncJobDao(this);
  late final SyncLeaseDao syncLeaseDao = SyncLeaseDao(this);
  late final RemoteCacheDao remoteCacheDao = RemoteCacheDao(this);
  late final SyncConflictDao syncConflictDao = SyncConflictDao(this);

  @override
  int get schemaVersion => 23;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      beforeOpen: (details) async {
        await customStatement("PRAGMA journal_mode=WAL");
        await customStatement("PRAGMA synchronous=NORMAL");
        await customStatement("PRAGMA cache_size=-16000");
        await customStatement("PRAGMA mmap_size=268435456");
        await customStatement("PRAGMA busy_timeout=5000");
        await customStatement("PRAGMA temp_store=MEMORY");
        await customStatement("PRAGMA optimize");
      },
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.createAll();
        }
        if (from < 3) {
          await _addColumn(m, metronIssues, metronIssues.variantsJson);
          await _addColumn(m, metronIssues, metronIssues.reprintsJson);
        }
        if (from < 4) {
          await _createIndex(m, idxLibRead);
          await _createIndex(m, idxLibStatus);
          await _createIndex(m, idxMetronIssuesSeries);
          await _createIndex(m, idxIssueCreatorsCreator);
          await _createIndex(m, idxIssueCharactersCharacter);
          await _createIndex(m, idxIssueArcsArc);
          await _createIndex(m, idxIssueTeamsTeam);
          await _createIndex(m, idxIssueUniversesUniverse);
        }
        if (from < 5) {
          await _createIndex(m, idxLibStatusRead);
          await _createIndex(m, idxPullReleaseStatus);
          await _createIndex(m, idxActivitySeries);
          await _createIndex(m, idxActivityIssue);
          await _createIndex(m, idxActivityEventTime);
          await _createIndex(m, idxRliList);
          await _createIndex(m, idxMetronSeriesName);
          await _createIndex(m, idxMrliList);
        }
        if (from < 6) {
          await _createIndex(m, idxActivitySeriesTimestamp);
        }
        if (from < 7) {
          await _addColumn(m, metronSeries, metronSeries.seriesTypeName);
        }
        if (from < 8) {
          await _addColumn(m, readingListItems, readingListItems.createdAt);
          await _addColumn(m, readingListItems, readingListItems.updatedAt);
          await _backfillReadingListItemTimestamps();
          await syncMetaDao.deleteByKey("last_uploaded_timestamp");
        }
        if (from < 9) {
          await _addColumn(m, readingLists, readingLists.metronArcId);
        }
        if (from < 11) {
          await _addColumn(m, activityEvents, activityEvents.batchId);
        }
        if (from < 12) {
          await m.createTable(offlineWriteQueue);
          await _createIndex(m, idxOfflineQueueStatus);
          await _createIndex(m, idxOfflineQueueCreated);
        }
        if (from < 13) {
          await _addColumn(m, libraryItems, libraryItems.metronCollectionId);
          await _addColumn(m, libraryItems, libraryItems.syncStatus);
          await _createIndex(m, idxLibMetronCollectionId);
          await _createIndex(m, idxLibSyncStatus);
        }
        if (from < 14) {
          await _addColumn(
            m,
            pullListEntries,
            pullListEntries.metronPullListId,
          );
          await _addColumn(m, pullListEntries, pullListEntries.syncStatus);
          await _createIndex(m, idxPullSyncStatus);
          await _addColumn(
            m,
            seriesSubscriptions,
            seriesSubscriptions.metronPullListId,
          );
          await _addColumn(
            m,
            seriesSubscriptions,
            seriesSubscriptions.syncStatus,
          );
          await _createIndex(m, idxSubSyncStatus);
        }
        if (from < 15) {
          await m.createTable(wishlistItems);
          await _createIndex(m, idxWishlistIssue);
          await _createIndex(m, idxWishlistSeries);
          await _createIndex(m, idxWishlistSyncStatus);
        }
        if (from < 16) {
          await _addColumn(
            m,
            offlineWriteQueue,
            offlineWriteQueue.lastAttemptAt,
          );
        }
        if (from < 17) {
          await _migrateWishlistFromLibraryItems();
        }
        if (from < 18) {
          await customStatement("DROP TABLE IF EXISTS api_cache");
          await customStatement("DROP TABLE IF EXISTS image_cache");
          await customStatement(
            "DROP TABLE IF EXISTS superhero_character_cache",
          );
        }
        if (from < 19) {
          await _addColumn(m, metronIssues, metronIssues.issueName);
          await _addColumn(m, metronCharacters, metronCharacters.slug);
          await m.createTable(pagedQueryCaches);
          await m.createTable(pagedQueryItems);
          // Paged page payloads moved out of the settings key-value store
          // into normalized tables; drop the abandoned JSON keys.
          await customStatement(
            "DELETE FROM app_settings WHERE key LIKE 'paged\\_cache%' ESCAPE '\\'",
          );
        }
        if (from < 20) {
          await _addColumn(m, libraryItems, libraryItems.remoteModified);
          await _addColumn(m, libraryItems, libraryItems.lastSeenScanId);
          await _addColumn(m, libraryItems, libraryItems.deletedAt);
          await _addColumn(
            m,
            seriesSubscriptions,
            seriesSubscriptions.remoteModified,
          );
          await _addColumn(
            m,
            seriesSubscriptions,
            seriesSubscriptions.lastSeenScanId,
          );
          await _addColumn(
            m,
            seriesSubscriptions,
            seriesSubscriptions.deletedAt,
          );
          await _addColumn(m, wishlistItems, wishlistItems.localId);
          await _addColumn(m, wishlistItems, wishlistItems.remoteModified);
          await _addColumn(m, wishlistItems, wishlistItems.lastSeenScanId);
          await _addColumn(m, wishlistItems, wishlistItems.deletedAt);
          await m.createTable(outboxOperations);
          await m.createTable(syncCursors);
          await m.createTable(syncJobs);
          await m.createTable(syncLeases);
          await m.createTable(remoteCacheEntries);
          await m.createTable(syncConflicts);
          await _createIndex(m, idxOutboxReady);
          await _createIndex(m, idxOutboxEntity);
          await _createIndex(m, idxSyncJobsDue);
          await _createIndex(m, idxRemoteCacheExpiry);
          await _createIndex(m, idxSyncConflictsOpen);
          await _backfillV20LocalIdentifiers();
          await _backfillV20OutboxAndCursors();
        }
        if (from < 21) {
          await _requeueMisaddressedOperations();
        }
        if (from < 22) {
          await _addFormatsToSeriesNames();
        }
        if (from < 23) {
          // Up to 1.3.5 nothing was sent to Metron, and up to 3.1.0 comics
          // changed several at a time from a series' page were not. Without
          // this, a full sync would take them for deleted there.
          await queueUnsentLibrary(this, onlyComics: from >= 13);
        }
      },
    );
  }

  /// Adds a column unless it is there already: [Migrator.createTable] makes
  /// tables as they are today, and an update that failed halfway starts again
  /// from the beginning.
  Future<void> _addColumn(
    Migrator m,
    TableInfo<Table, dynamic> table,
    GeneratedColumn<Object> column,
  ) async {
    final rows = await customSelect(
      "PRAGMA table_info(${table.actualTableName})",
    ).get();
    if (rows.any((row) => row.read<String>("name") == column.name)) return;
    await m.addColumn(table, column);
  }

  Future<void> _createIndex(Migrator m, Index index) async {
    await customStatement("DROP INDEX IF EXISTS ${index.entityName}");
    await m.createIndex(index);
  }

  Future<void> _backfillReadingListItemTimestamps() async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final column in ["created_at", "updated_at"]) {
      // Not with the tables of today, which have columns that come later.
      await customStatement(
        "UPDATE reading_list_items SET $column = COALESCE((SELECT updated_at "
        "FROM reading_lists l WHERE l.id = reading_list_items.list_id), ?)",
        [now],
      );
    }
  }

  /// Versions up to 2.2.2 stored the collected edition of a series under the
  /// same name as the series itself, and some names with their year.
  Future<void> _addFormatsToSeriesNames() async {
    final rows = await customSelect(
      "SELECT s.id, s.name, s.year_began, s.series_type_name, "
      "(SELECT i.issue_name FROM metron_issues i "
      "WHERE i.series_id = s.id AND i.issue_name IS NOT NULL LIMIT 1) "
      "AS issue_name FROM metron_series s",
    ).get();
    for (final row in rows) {
      final stored = row.read<String>("name");
      final name = withoutYear(stored, row.readNullable<int>("year_began"));
      final title = titleWithFormat(
        name,
        row.readNullable<String>("series_type_name") ??
            formatInIssueName(row.readNullable<String>("issue_name"), name),
      );
      if (title == stored) continue;
      await (update(metronSeries)
            ..where((t) => t.id.equals(row.read<int>("id"))))
          .write(MetronSeriesCompanion(name: Value(title)));
      for (final table in ["activity_events", "wishlist_items"]) {
        await customStatement(
          "UPDATE $table SET series_name = ? WHERE series_id = ?",
          [title, row.read<int>("id")],
        );
      }
    }
  }

  /// Versions up to 2.2.2 sent reads, wishlist additions and subscription
  /// changes without a usable ID, so Metron rejected them. Sends them again
  /// where they still match what the user has.
  Future<void> _requeueMisaddressedOperations() async {
    const requeue =
        "UPDATE outbox_operations SET state = 'pending', attempt_count = 0, "
        "not_before = NULL, last_error_code = NULL, last_error_message = NULL ";
    const blocked = "state IN ('blocked', 'conflict')";

    await customStatement(
      "$requeue WHERE entity_type = 'scrobble' AND $blocked AND EXISTS ("
      "SELECT 1 FROM library_items li WHERE li.is_read = 1 "
      "AND li.deleted_at IS NULL "
      "AND 'scrobble-' || li.metron_issue_id = entity_local_id)",
    );
    await customStatement(
      "$requeue WHERE entity_type = 'wishlist' AND operation = 'create' "
      "AND $blocked AND EXISTS ("
      "SELECT 1 FROM wishlist_items w WHERE w.deleted_at IS NULL "
      "AND 'wish-' || w.issue_id = entity_local_id)",
    );
    await customStatement(
      "$requeue WHERE entity_type = 'subscription' AND operation = 'create' "
      "AND $blocked AND EXISTS ("
      "SELECT 1 FROM series_subscriptions s WHERE s.is_active = 1 "
      "AND 'sub-' || s.metron_series_id = entity_local_id)",
    );
    // Metron's "not found" was taken to mean the series was already removed.
    await customStatement(
      "$requeue WHERE entity_type = 'subscription' AND operation = 'delete' "
      "AND state IN ('done', 'blocked', 'conflict') AND EXISTS ("
      "SELECT 1 FROM series_subscriptions s WHERE s.is_active = 0 "
      "AND s.sync_status <> 'synced' "
      "AND 'sub-' || s.metron_series_id = entity_local_id)",
    );
  }

  Future<void> _migrateWishlistFromLibraryItems() async {
    final wishlistRows = await customSelect(
      "SELECT li.*, ms.name AS series_name, ms.volume, ms.year_began, "
      "mi.number AS issue_number "
      "FROM library_items li "
      "LEFT JOIN metron_series ms ON ms.id = li.metron_series_id "
      "LEFT JOIN metron_issues mi ON mi.id = li.metron_issue_id "
      "WHERE li.ownership_status = 'wishlist'",
      readsFrom: {libraryItems},
    ).get();

    for (final row in wishlistRows) {
      final issueId = row.read<int>("metron_issue_id");
      final seriesId = row.read<int>("metron_series_id");
      final seriesName = row.read<String?>("series_name") ?? "Series $seriesId";
      final issueNumber = row.read<String?>("issue_number") ?? "";
      final volume = row.read<int?>("volume");
      final yearBegan = row.read<int?>("year_began");
      final pricePaid = row.read<double?>("price_paid");
      final conditionGrade = row.read<String?>("condition_grade");
      final notes = row.read<String?>("notes");
      final createdAt = row.read<String>("created_at");
      final updatedAt = row.read<String>("updated_at");
      final syncStatus = row.read<String>("sync_status");

      await into(wishlistItems).insertOnConflictUpdate(
        WishlistItemsCompanion(
          id: Value(issueId),
          issueId: Value(issueId),
          seriesId: Value(seriesId),
          seriesName: Value(seriesName),
          issueNumber: Value(issueNumber),
          seriesVolume: Value(volume),
          seriesYearBegan: Value(yearBegan),
          imageUrl: const Value.absent(),
          priority: const Value(3),
          desiredGrade: Value(
            conditionGrade != null ? double.tryParse(conditionGrade) : null,
          ),
          maxPrice: Value(pricePaid),
          notes: Value(notes),
          syncStatus: Value(syncStatus),
          createdAt: Value(createdAt),
          updatedAt: Value(updatedAt),
        ),
      );
    }

    await (delete(
      libraryItems,
    )..where((t) => t.ownershipStatus.equals("wishlist"))).go();
  }

  Future<void> _backfillV20LocalIdentifiers() async {
    await customStatement(
      "UPDATE wishlist_items SET local_id = 'wish-' || issue_id "
      "WHERE local_id IS NULL",
    );
  }

  Future<void> _backfillV20OutboxAndCursors() async {
    // 1. Backfill legacy offline_write_queue into outbox_operations
    try {
      final legacyRows = await customSelect(
        "SELECT id, operation, entity_type, entity_id, payload, created_at, "
        "retry_count, status, last_error, last_attempt_at "
        "FROM offline_write_queue WHERE status IN ('pending', 'failed')",
      ).get();

      for (final row in legacyRows) {
        final id = row.read<int>("id");
        final operation = row.read<String>("operation");
        final rawEntityType = row.read<String>("entity_type");
        final entityId = row.read<String?>("entity_id") ?? "$id";
        final payload = row.read<String>("payload");
        final createdAtMs = row.read<int>("created_at");
        final retryCount = row.read<int>("retry_count");
        final status = row.read<String>("status");
        final lastError = row.read<String?>("last_error");
        final lastAttemptMs = row.read<int?>("last_attempt_at");

        final entityType = rawEntityType == "wish_list"
            ? "wishlist"
            : rawEntityType;
        final outboxId = "legacy_owq_$id";
        final coalesceKey = "$entityType:$entityId";
        final createdAt = DateTime.fromMillisecondsSinceEpoch(
          createdAtMs,
          isUtc: true,
        );
        final updatedAt = DateTime.fromMillisecondsSinceEpoch(
          lastAttemptMs ?? createdAtMs,
          isUtc: true,
        );
        final state = status == "failed" ? "failed" : "pending";
        final remoteId = int.tryParse(entityId);

        await into(outboxOperations).insertOnConflictUpdate(
          OutboxOperationsCompanion(
            id: Value(outboxId),
            accountId: const Value("default"),
            entityType: Value(entityType),
            entityLocalId: Value(entityId),
            entityRemoteId: Value(remoteId),
            operation: Value(operation),
            payloadJson: Value(payload),
            coalesceKey: Value(coalesceKey),
            state: Value(state),
            attemptCount: Value(retryCount),
            lastErrorMessage: Value(lastError),
            createdAt: Value(createdAt),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    } catch (_) {
      // Table might not exist or error during select in non-standard fixtures
    }

    // 2. Map legacy sync timestamps conservatively to complete cursors
    try {
      final metaRows = await customSelect(
        "SELECT key, value FROM sync_meta WHERE key IN "
        "('metron_last_collection_sync', 'metron_last_pull_list_sync', 'metron_last_wishlist_sync')",
      ).get();

      for (final row in metaRows) {
        final key = row.read<String>("key");
        final val = row.read<String>("value");
        final dt = DateTime.tryParse(val);
        if (dt != null) {
          final resource = switch (key) {
            "metron_last_collection_sync" => "collection",
            "metron_last_pull_list_sync" => "pull_series",
            "metron_last_wishlist_sync" => "wishlist",
            _ => null,
          };
          if (resource != null) {
            final cursorJson = jsonEncode({
              "watermark": dt.toUtc().toIso8601String(),
              "migratedFromSyncMeta": true,
            });
            await into(syncCursors).insertOnConflictUpdate(
              SyncCursorsCompanion(
                accountId: const Value("default"),
                resource: Value(resource),
                cursorJson: Value(cursorJson),
                isComplete: const Value(true),
                updatedAt: Value(dt.toUtc()),
              ),
            );
          }
        }
      }
    } catch (_) {}
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File("${dbFolder.path}/takion.sqlite");

    return NativeDatabase.createInBackground(
      file,
      logStatements: false,
      cachePreparedStatements: true,
      readPool: 2,
    );
  });
}
