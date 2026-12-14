import "dart:io";

import "package:sqlite3/sqlite3.dart";

/// Makes a database as version 2.1.0 to 2.2.2 of the app left it, with the
/// tables of that time. Tests of an upgrade start from here rather than from
/// the tables of today, which would hide a missing step.
Database createDatabaseV20(File file) => sqlite3.open(file.path)
  ..execute(_schemaV20)
  ..userVersion = 20;

/// Makes a database as version 1.2.0 to 1.3.5 of the app left it.
Database createDatabaseV11(File file) {
  final db = createDatabaseV20(file);
  for (final index in const [
    "idx_lib_metron_collection_id",
    "idx_lib_sync_status",
    "idx_pull_sync_status",
    "idx_sub_sync_status",
  ]) {
    db.execute("DROP INDEX $index");
  }
  const added = {
    "library_items": [
      "metron_collection_id",
      "sync_status",
      "remote_modified",
      "last_seen_scan_id",
      "deleted_at",
    ],
    "pull_list_entries": ["metron_pull_list_id", "sync_status"],
    "series_subscriptions": [
      "metron_pull_list_id",
      "sync_status",
      "remote_modified",
      "last_seen_scan_id",
      "deleted_at",
    ],
    "metron_issues": ["issue_name"],
    "metron_characters": ["slug"],
  };
  for (final MapEntry(key: table, value: columns) in added.entries) {
    for (final column in columns) {
      db.execute("ALTER TABLE $table DROP COLUMN $column");
    }
  }
  for (final table in const [
    "offline_write_queue",
    "wishlist_items",
    "paged_query_caches",
    "paged_query_items",
    "outbox_operations",
    "sync_cursors",
    "sync_jobs",
    "sync_leases",
    "remote_cache_entries",
    "sync_conflicts",
  ]) {
    db.execute("DROP TABLE $table");
  }
  return db
    ..execute("CREATE TABLE api_cache (key TEXT PRIMARY KEY, value TEXT)")
    ..execute("CREATE TABLE image_cache (key TEXT PRIMARY KEY, value TEXT)")
    ..userVersion = 11;
}

const _schemaV20 = '''
CREATE TABLE "activity_events" ("id" TEXT NOT NULL, "user_id" TEXT NOT NULL, "series_id" INTEGER NULL, "issue_id" INTEGER NULL, "event_type" TEXT NOT NULL, "series_name" TEXT NULL, "issue_number" TEXT NULL, "image_url" TEXT NULL, "metadata" TEXT NULL, "batch_id" TEXT NULL, "timestamp" TEXT NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "app_settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
CREATE TABLE "associated_series" ("series_id" INTEGER NOT NULL, "associated_series_id" INTEGER NOT NULL, PRIMARY KEY ("series_id", "associated_series_id"));
CREATE TABLE "character_creators" ("character_id" INTEGER NOT NULL, "creator_id" INTEGER NOT NULL, PRIMARY KEY ("character_id", "creator_id"));
CREATE TABLE "character_teams" ("character_id" INTEGER NOT NULL, "team_id" INTEGER NOT NULL, PRIMARY KEY ("character_id", "team_id"));
CREATE TABLE "character_universes" ("character_id" INTEGER NOT NULL, "universe_id" INTEGER NOT NULL, PRIMARY KEY ("character_id", "universe_id"));
CREATE TABLE "creator_teams" ("creator_id" INTEGER NOT NULL, "team_id" INTEGER NOT NULL, PRIMARY KEY ("creator_id", "team_id"));
CREATE TABLE "favorite_characters" ("metron_character_id" INTEGER NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("metron_character_id"));
CREATE TABLE "favorite_creators" ("metron_creator_id" INTEGER NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("metron_creator_id"));
CREATE TABLE "favorite_issues" ("metron_issue_id" INTEGER NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("metron_issue_id"));
CREATE TABLE "favorite_reading_lists" ("reading_list_id" TEXT NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("reading_list_id"));
CREATE TABLE "favorite_series" ("metron_series_id" INTEGER NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("metron_series_id"));
CREATE TABLE "issue_arcs" ("issue_id" INTEGER NOT NULL, "arc_id" INTEGER NOT NULL, "sort_order" INTEGER NULL, PRIMARY KEY ("issue_id", "arc_id"));
CREATE TABLE "issue_characters" ("issue_id" INTEGER NOT NULL, "character_id" INTEGER NOT NULL, "sort_order" INTEGER NULL, PRIMARY KEY ("issue_id", "character_id"));
CREATE TABLE "issue_creators" ("issue_id" INTEGER NOT NULL, "creator_id" INTEGER NOT NULL, "role" TEXT NULL, "sort_order" INTEGER NULL, PRIMARY KEY ("issue_id", "creator_id"));
CREATE TABLE "issue_imprints" ("issue_id" INTEGER NOT NULL, "imprint_id" INTEGER NOT NULL, PRIMARY KEY ("issue_id", "imprint_id"));
CREATE TABLE "issue_teams" ("issue_id" INTEGER NOT NULL, "team_id" INTEGER NOT NULL, "sort_order" INTEGER NULL, PRIMARY KEY ("issue_id", "team_id"));
CREATE TABLE "issue_universes" ("issue_id" INTEGER NOT NULL, "universe_id" INTEGER NOT NULL, "sort_order" INTEGER NULL, PRIMARY KEY ("issue_id", "universe_id"));
CREATE TABLE "library_items" ("id" TEXT NOT NULL, "user_id" TEXT NOT NULL, "metron_issue_id" INTEGER NOT NULL, "metron_series_id" INTEGER NOT NULL, "ownership_status" TEXT NOT NULL, "is_read" INTEGER NOT NULL CHECK ("is_read" IN (0, 1)), "metron_collection_id" INTEGER NULL, "sync_status" TEXT NOT NULL DEFAULT 'synced', "rating" INTEGER NULL, "purchase_date" TEXT NULL, "price_paid" REAL NULL, "quantity_owned" INTEGER NOT NULL DEFAULT 1, "format" TEXT NOT NULL, "first_read_at" TEXT NULL, "condition_grade" TEXT NULL, "acquired_on" TEXT NULL, "notes" TEXT NULL, "remote_modified" TEXT NULL, "last_seen_scan_id" TEXT NULL, "deleted_at" TEXT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "library_read_logs" ("id" TEXT NOT NULL, "user_id" TEXT NOT NULL, "collection_item_id" TEXT NOT NULL, "read_at" TEXT NOT NULL, "notes" TEXT NULL, "created_at" TEXT NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "metron_arcs" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_characters" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "slug" TEXT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "alias_json" TEXT NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_creators" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "birth" TEXT NULL, "death" TEXT NULL, "alias_json" TEXT NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_imprints" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "publisher_id" INTEGER NULL, "image_url" TEXT NULL, "description" TEXT NULL, "founded" INTEGER NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_issues" ("id" INTEGER NOT NULL, "number" TEXT NOT NULL, "issue_name" TEXT NULL, "series_id" INTEGER NULL, "cover_date" TEXT NULL, "store_date" TEXT NULL, "foc_date" TEXT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "page_count" INTEGER NULL, "price" TEXT NULL, "sku" TEXT NULL, "upc" TEXT NULL, "isbn" TEXT NULL, "cover_hash" TEXT NULL, "publisher_id" INTEGER NULL, "imprint_id" INTEGER NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "variants_json" TEXT NULL, "reprints_json" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_publishers" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "country" TEXT NULL, "founded" INTEGER NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_reading_list_items" ("list_id" INTEGER NOT NULL, "target_id" INTEGER NOT NULL, "order" INTEGER NULL, "issue_type" TEXT NULL, PRIMARY KEY ("list_id", "target_id"));
CREATE TABLE "metron_reading_lists" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "slug" TEXT NULL, "user_id" INTEGER NULL, "description" TEXT NULL, "image_url" TEXT NULL, "list_type" TEXT NULL, "is_private" INTEGER NULL CHECK ("is_private" IN (0, 1)), "attribution_source" TEXT NULL, "attribution_url" TEXT NULL, "average_rating" REAL NULL, "rating_count" INTEGER NULL, "items_url" TEXT NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_series" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "sort_name" TEXT NULL, "volume" INTEGER NULL, "series_type_id" INTEGER NULL, "series_type_name" TEXT NULL, "status" TEXT NULL, "publisher_id" INTEGER NULL, "imprint_id" INTEGER NULL, "year_began" INTEGER NULL, "year_end" INTEGER NULL, "description" TEXT NULL, "issue_count" INTEGER NULL, "computed_cover_url" TEXT NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_teams" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "image_url" TEXT NULL, "description" TEXT NULL, "cv_id" INTEGER NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "metron_universes" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "designation" TEXT NULL, "publisher_id" INTEGER NULL, "image_url" TEXT NULL, "description" TEXT NULL, "gcd_id" INTEGER NULL, "resource_url" TEXT NULL, "modified" TEXT NULL, "is_fully_hydrated" INTEGER NOT NULL DEFAULT 0 CHECK ("is_fully_hydrated" IN (0, 1)), PRIMARY KEY ("id"));
CREATE TABLE "offline_write_queue" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "operation" TEXT NOT NULL, "entity_type" TEXT NOT NULL, "entity_id" TEXT NULL, "payload" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "retry_count" INTEGER NOT NULL DEFAULT 0, "status" TEXT NOT NULL DEFAULT 'pending', "last_error" TEXT NULL, "last_attempt_at" INTEGER NULL);
CREATE TABLE "outbox_operations" ("id" TEXT NOT NULL, "account_id" TEXT NOT NULL, "entity_type" TEXT NOT NULL, "entity_local_id" TEXT NOT NULL, "entity_remote_id" INTEGER NULL, "operation" TEXT NOT NULL, "payload_json" TEXT NOT NULL, "coalesce_key" TEXT NOT NULL, "depends_on_id" TEXT NULL, "state" TEXT NOT NULL DEFAULT 'pending', "attempt_count" INTEGER NOT NULL DEFAULT 0, "not_before" INTEGER NULL, "base_remote_modified" TEXT NULL, "last_error_code" TEXT NULL, "last_error_message" TEXT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "paged_query_caches" ("cache_key_prefix" TEXT NOT NULL, "page_key" TEXT NOT NULL, "count" INTEGER NULL, "next" TEXT NULL, "previous" TEXT NULL, "cached_at" TEXT NOT NULL, PRIMARY KEY ("cache_key_prefix", "page_key"));
CREATE TABLE "paged_query_items" ("cache_key_prefix" TEXT NOT NULL, "page_key" TEXT NOT NULL, "position" INTEGER NOT NULL, "entity_id" INTEGER NOT NULL, PRIMARY KEY ("cache_key_prefix", "page_key", "position"));
CREATE TABLE "pull_list_entries" ("id" TEXT NOT NULL, "user_id" TEXT NOT NULL, "metron_issue_id" INTEGER NOT NULL, "metron_series_id" INTEGER NOT NULL, "metron_pull_list_id" INTEGER NULL, "sync_status" TEXT NOT NULL DEFAULT 'synced', "entry_status" TEXT NOT NULL, "release_date" INTEGER NULL, "source" TEXT NOT NULL, "generated_at" TEXT NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "reading_list_items" ("id" TEXT NOT NULL, "list_id" TEXT NOT NULL, "target_id" TEXT NOT NULL, "is_series" INTEGER NOT NULL CHECK ("is_series" IN (0, 1)), "role" TEXT NOT NULL, "is_read" INTEGER NOT NULL CHECK ("is_read" IN (0, 1)), "sort_order" INTEGER NOT NULL, "created_at" TEXT NULL, "updated_at" TEXT NULL, PRIMARY KEY ("id"));
CREATE TABLE "reading_lists" ("id" TEXT NOT NULL, "title" TEXT NOT NULL, "description" TEXT NOT NULL, "is_ordered" INTEGER NOT NULL CHECK ("is_ordered" IN (0, 1)), "content_type" TEXT NOT NULL, "items_json" TEXT NOT NULL, "metron_source_id" INTEGER NULL, "metron_arc_id" INTEGER NULL, "metron_attribution_source" TEXT NULL, "metron_attribution_url" TEXT NULL, "metron_image_url" TEXT NULL, "metron_list_type" TEXT NULL, "last_synced_at" TEXT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "remote_cache_entries" ("account_id" TEXT NOT NULL, "cache_key" TEXT NOT NULL, "etag" TEXT NULL, "last_modified" TEXT NULL, "payload_json" TEXT NULL, "fetched_at" INTEGER NOT NULL, "stale_at" INTEGER NOT NULL, "last_accessed_at" INTEGER NOT NULL, "is_pinned" INTEGER NOT NULL DEFAULT 0 CHECK ("is_pinned" IN (0, 1)), PRIMARY KEY ("account_id", "cache_key"));
CREATE TABLE "series_arcs" ("series_id" INTEGER NOT NULL, "arc_id" INTEGER NOT NULL, PRIMARY KEY ("series_id", "arc_id"));
CREATE TABLE "series_name_index" ("normalized_name" TEXT NOT NULL, "original_name" TEXT NOT NULL, PRIMARY KEY ("normalized_name"));
CREATE TABLE "series_subscriptions" ("id" TEXT NOT NULL, "user_id" TEXT NOT NULL, "metron_series_id" INTEGER NOT NULL, "metron_pull_list_id" INTEGER NULL, "sync_status" TEXT NOT NULL DEFAULT 'synced', "is_active" INTEGER NOT NULL CHECK ("is_active" IN (0, 1)), "auto_add_pull" INTEGER NOT NULL DEFAULT 0 CHECK ("auto_add_pull" IN (0, 1)), "subscribed_at" TEXT NOT NULL, "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, "remote_modified" TEXT NULL, "last_seen_scan_id" TEXT NULL, "deleted_at" TEXT NULL, PRIMARY KEY ("id"));
CREATE TABLE "series_teams" ("series_id" INTEGER NOT NULL, "team_id" INTEGER NOT NULL, PRIMARY KEY ("series_id", "team_id"));
CREATE TABLE "series_universes" ("series_id" INTEGER NOT NULL, "universe_id" INTEGER NOT NULL, PRIMARY KEY ("series_id", "universe_id"));
CREATE TABLE "sync_conflicts" ("id" TEXT NOT NULL, "account_id" TEXT NOT NULL, "entity_type" TEXT NOT NULL, "entity_local_id" TEXT NOT NULL, "entity_remote_id" INTEGER NULL, "local_payload_json" TEXT NOT NULL, "remote_payload_json" TEXT NULL, "state" TEXT NOT NULL DEFAULT 'open', "resolution" TEXT NULL, "created_at" INTEGER NOT NULL, "resolved_at" INTEGER NULL, PRIMARY KEY ("id"));
CREATE TABLE "sync_cursors" ("account_id" TEXT NOT NULL, "resource" TEXT NOT NULL, "cursor_json" TEXT NOT NULL, "is_complete" INTEGER NOT NULL DEFAULT 1 CHECK ("is_complete" IN (0, 1)), "updated_at" INTEGER NOT NULL, PRIMARY KEY ("account_id", "resource"));
CREATE TABLE "sync_jobs" ("id" TEXT NOT NULL, "account_id" TEXT NOT NULL, "resource" TEXT NULL, "reason" TEXT NOT NULL, "state" TEXT NOT NULL DEFAULT 'pending', "priority" INTEGER NOT NULL DEFAULT 0, "not_before" INTEGER NULL, "started_at" INTEGER NULL, "finished_at" INTEGER NULL, "last_error" TEXT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "sync_leases" ("name" TEXT NOT NULL, "owner_id" TEXT NOT NULL, "expires_at" INTEGER NOT NULL, "heartbeat_at" INTEGER NOT NULL, PRIMARY KEY ("name"));
CREATE TABLE "sync_meta" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
CREATE TABLE "team_universes" ("team_id" INTEGER NOT NULL, "universe_id" INTEGER NOT NULL, PRIMARY KEY ("team_id", "universe_id"));
CREATE TABLE "wishlist_items" ("id" INTEGER NOT NULL, "issue_id" INTEGER NOT NULL, "series_id" INTEGER NOT NULL, "series_name" TEXT NOT NULL, "issue_number" TEXT NOT NULL, "series_volume" INTEGER NULL, "series_year_began" INTEGER NULL, "cover_date" INTEGER NULL, "store_date" INTEGER NULL, "image_url" TEXT NULL, "priority" INTEGER NOT NULL DEFAULT 3, "desired_grade" REAL NULL, "max_price" REAL NULL, "max_price_currency" TEXT NOT NULL DEFAULT 'USD', "notes" TEXT NULL, "added_on" INTEGER NULL, "modified" INTEGER NULL, "sync_status" TEXT NOT NULL DEFAULT 'synced', "created_at" TEXT NOT NULL, "updated_at" TEXT NOT NULL, "local_id" TEXT NULL, "remote_modified" TEXT NULL, "last_seen_scan_id" TEXT NULL, "deleted_at" TEXT NULL, PRIMARY KEY ("id"));
CREATE INDEX idx_activity_event_time ON activity_events (event_type, timestamp);
CREATE INDEX idx_activity_issue ON activity_events (issue_id);
CREATE INDEX idx_activity_series ON activity_events (series_id);
CREATE INDEX idx_activity_series_timestamp ON activity_events (series_id, timestamp);
CREATE INDEX idx_activity_timestamp ON activity_events (timestamp);
CREATE INDEX idx_issue_arcs_arc ON issue_arcs (arc_id);
CREATE INDEX idx_issue_characters_character ON issue_characters (character_id);
CREATE INDEX idx_issue_creators_creator ON issue_creators (creator_id);
CREATE INDEX idx_issue_teams_team ON issue_teams (team_id);
CREATE INDEX idx_issue_universes_universe ON issue_universes (universe_id);
CREATE INDEX idx_lib_issue ON library_items (metron_issue_id);
CREATE INDEX idx_lib_metron_collection_id ON library_items (metron_collection_id);
CREATE INDEX idx_lib_read ON library_items (is_read);
CREATE INDEX idx_lib_series ON library_items (metron_series_id);
CREATE INDEX idx_lib_status ON library_items (ownership_status);
CREATE INDEX idx_lib_status_read ON library_items (ownership_status, is_read);
CREATE INDEX idx_lib_sync_status ON library_items (sync_status);
CREATE INDEX idx_metron_issues_series ON metron_issues (series_id);
CREATE INDEX idx_metron_series_name ON metron_series (name);
CREATE INDEX idx_mrli_list ON metron_reading_list_items (list_id);
CREATE INDEX idx_offline_queue_created ON offline_write_queue (created_at);
CREATE INDEX idx_offline_queue_status ON offline_write_queue (status);
CREATE INDEX idx_outbox_entity ON outbox_operations (account_id, coalesce_key, state);
CREATE INDEX idx_outbox_ready ON outbox_operations (account_id, state, not_before);
CREATE INDEX idx_pull_issue ON pull_list_entries (metron_issue_id);
CREATE INDEX idx_pull_release ON pull_list_entries (release_date);
CREATE INDEX idx_pull_release_status ON pull_list_entries (release_date, entry_status);
CREATE INDEX idx_pull_series ON pull_list_entries (metron_series_id);
CREATE INDEX idx_pull_sync_status ON pull_list_entries (sync_status);
CREATE INDEX idx_readlog_item ON library_read_logs (collection_item_id);
CREATE INDEX idx_remote_cache_expiry ON remote_cache_entries (account_id, stale_at);
CREATE INDEX idx_rli_list ON reading_list_items (list_id);
CREATE INDEX idx_sub_series ON series_subscriptions (metron_series_id);
CREATE INDEX idx_sub_sync_status ON series_subscriptions (sync_status);
CREATE INDEX idx_sync_conflicts_open ON sync_conflicts (account_id, state);
CREATE INDEX idx_sync_jobs_due ON sync_jobs (account_id, state, not_before);
CREATE INDEX idx_wishlist_issue ON wishlist_items (issue_id);
CREATE INDEX idx_wishlist_series ON wishlist_items (series_id);
CREATE INDEX idx_wishlist_sync_status ON wishlist_items (sync_status);
''';
