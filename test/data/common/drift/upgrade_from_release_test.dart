import "dart:io";

import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart" show Database;
import "package:takion/src/data/common/drift/database.dart";

import "../../../fixtures/old_databases.dart";

/// Opens the databases that released versions left on people's phones. Their
/// data may exist nowhere else.
void main() {
  late Directory directory;
  late File file;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp("takion_upgrade");
    file = File("${directory.path}/takion.db");
  });

  tearDown(() => directory.delete(recursive: true));

  const then = "2026-11-10T00:00:00.000Z";

  /// What every release had: 40 owned comics of two series, half of them read,
  /// and some of everything else.
  void addLibrary(Database db) {
    db
      ..execute(
        "INSERT INTO metron_series (id, name, year_began, series_type_name) "
        "VALUES (1, 'Saga', 2012, 'Ongoing Series'), "
        "(2, 'Absolute Batman', 2024, 'Trade Paperback')",
      )
      ..execute(
        "INSERT INTO app_settings (key, value) VALUES "
        "('has_seen_onboarding', 'true'), ('metron_api_token', 'secret')",
      )
      ..execute(
        "INSERT INTO reading_lists (id, title, description, is_ordered, "
        "content_type, items_json, created_at, updated_at) VALUES "
        "('list', 'To read', '', 1, 'issues', '[]', '$then', '$then')",
      )
      ..execute(
        "INSERT INTO reading_list_items (id, list_id, target_id, is_series, "
        "role, is_read, sort_order, created_at, updated_at) VALUES "
        "('entry', 'list', '3', 0, 'core', 1, 0, '$then', '$then')",
      )
      ..execute(
        "INSERT INTO favorite_issues (metron_issue_id, created_at, updated_at) "
        "VALUES (3, '$then', '$then')",
      )
      ..execute(
        "INSERT INTO series_subscriptions (id, user_id, metron_series_id, "
        "is_active, subscribed_at, created_at, updated_at) VALUES "
        "('sub-1', 'local-user', 1, 1, '$then', '$then', '$then')",
      )
      ..execute(
        "INSERT INTO pull_list_entries (id, user_id, metron_issue_id, "
        "metron_series_id, entry_status, source, generated_at, created_at, "
        "updated_at) VALUES ('pull-3', 'local-user', 3, 1, 'pulled', "
        "'subscription', '$then', '$then', '$then')",
      );
    for (var id = 1; id <= 40; id++) {
      final series = id.isOdd ? 1 : 2;
      final isRead = id <= 20 ? 1 : 0;
      db
        ..execute(
          "INSERT INTO metron_issues (id, number, series_id) VALUES (?, ?, ?)",
          [id, "$id", series],
        )
        ..execute(
          "INSERT INTO library_items (id, user_id, metron_issue_id, "
          "metron_series_id, ownership_status, is_read, rating, notes, format, "
          "created_at, updated_at) VALUES "
          "(?, 'local-user', ?, ?, 'owned', ?, 4, 'Signed', 'print', ?, ?)",
          ["lib-$id", id, series, isRead, then, then],
        );
      if (isRead == 1) {
        db.execute(
          "INSERT INTO library_read_logs (id, user_id, collection_item_id, "
          "read_at, created_at) VALUES (?, 'local-user', ?, ?, ?)",
          ["log-$id", "lib-$id", then, then],
        );
      }
    }
  }

  Future<Map<String, Set<String>>> columnsOf(AppDatabase db) async => {
    for (final table in db.allTables)
      table.actualTableName: {
        for (final row
            in await db
                .customSelect("PRAGMA table_info(${table.actualTableName})")
                .get())
          row.read<String>("name"),
      },
  };

  Future<Set<String>> indexesOf(AppDatabase db) async => {
    for (final row
        in await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' "
              "AND name NOT LIKE 'sqlite_%'",
            )
            .get())
      row.read<String>("name"),
  };

  /// Upgrades [file], and checks that nothing of [addLibrary] got lost and that
  /// the tables are the same as in a new install.
  Future<AppDatabase> upgrade() async {
    final db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await columnsOf(db), await columnsOf(fresh));
    expect(await indexesOf(db), await indexesOf(fresh));

    final items = await db.select(db.libraryItems).get();
    expect(items, hasLength(40));
    expect(items.where((item) => item.isRead), hasLength(20));
    expect(items.every((item) => item.rating == 4), isTrue);
    expect(items.every((item) => item.notes == "Signed"), isTrue);
    expect(await db.select(db.libraryReadLogs).get(), hasLength(20));
    expect(await db.select(db.metronIssues).get(), hasLength(40));
    expect(await db.select(db.readingLists).get(), hasLength(1));
    expect(await db.select(db.readingListItems).get(), hasLength(1));
    expect(await db.select(db.favoriteIssues).get(), hasLength(1));
    expect(await db.select(db.seriesSubscriptions).get(), hasLength(1));
    expect(await db.select(db.pullListEntries).get(), hasLength(1));
    expect(await db.settingsDao.getString("metron_api_token"), "secret");
    expect(
      {for (final s in await db.select(db.metronSeries).get()) s.id: s.name},
      {1: "Saga", 2: "Absolute Batman TPB"},
    );
    return db;
  }

  test("a library from 2.2.2 is complete after the update", () async {
    final old = createDatabaseV20(file);
    addLibrary(old);
    old
      ..execute(
        "INSERT INTO wishlist_items (id, issue_id, series_id, series_name, "
        "issue_number, notes, created_at, updated_at) VALUES "
        "(50, 50, 2, 'Absolute Batman', '5', 'First print', '$then', '$then')",
      )
      ..execute(
        "INSERT INTO outbox_operations (id, account_id, entity_type, "
        "entity_local_id, operation, payload_json, coalesce_key, created_at, "
        "updated_at) VALUES ('op', 'local-user', 'collection', 'lib-1', "
        "'patch', '{}', 'lib-1', 0, 0)",
      )
      ..close();

    final db = await upgrade();
    final wish = (await db.select(db.wishlistItems).get()).single;
    expect(wish.seriesName, "Absolute Batman TPB");
    expect(wish.notes, "First print");
    // A change that was still waiting is still sent.
    final waiting = await db.select(db.outboxOperations).get();
    expect(waiting.map((op) => op.id), contains("op"));
    // Comics that never got an ID from Metron are sent as well.
    expect(
      {for (final op in waiting) op.entityType},
      {"collection", "scrobble"},
    );
  });

  /// Up to 1.3.5 the wishlist was a part of the library.
  void addWish(Database db) => db
    ..execute(
      "INSERT INTO metron_issues (id, number, series_id) VALUES (50, '5', 1)",
    )
    ..execute(
      "INSERT INTO library_items (id, user_id, metron_issue_id, "
      "metron_series_id, ownership_status, is_read, format, notes, "
      "created_at, updated_at) VALUES ('lib-50', 'local-user', 50, 1, "
      "'wishlist', 0, 'print', 'First print', '$then', '$then')",
    )
    ..execute("DELETE FROM metron_issues WHERE id = 40");

  Future<void> expectWish(AppDatabase db) async {
    final wish = (await db.select(db.wishlistItems).get()).single;
    expect(wish.issueId, 50);
    expect(wish.seriesName, "Saga");
    expect(wish.issueNumber, "5");
    expect(wish.notes, "First print");
  }

  test("a library from 1.3.5 is complete after the update", () async {
    final old = createDatabaseV11(file);
    addLibrary(old);
    addWish(old);
    old.close();

    await expectWish(await upgrade());
  });

  test("an update from 1.3.5 that failed halfway is finished", () async {
    final old = createDatabaseV11(file);
    addLibrary(old);
    addWish(old);
    // What 2.1.0 to 2.2.2 did before they stopped with an error.
    old
      ..execute(
        "CREATE TABLE offline_write_queue (id INTEGER PRIMARY KEY, operation "
        "TEXT NOT NULL, entity_type TEXT NOT NULL, entity_id TEXT, payload "
        "TEXT NOT NULL, created_at INTEGER NOT NULL, retry_count INTEGER NOT "
        "NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending', last_error "
        "TEXT, last_attempt_at INTEGER)",
      )
      ..execute(
        "CREATE INDEX idx_offline_queue_status ON offline_write_queue (status)",
      )
      ..execute(
        "ALTER TABLE library_items ADD COLUMN metron_collection_id INTEGER",
      )
      ..execute(
        "ALTER TABLE library_items ADD COLUMN sync_status TEXT NOT NULL "
        "DEFAULT 'synced'",
      )
      ..execute(
        "CREATE INDEX idx_lib_sync_status ON library_items (sync_status)",
      )
      ..close();

    await expectWish(await upgrade());
  });

  test("the first sync keeps a library that was never sent", () async {
    final old = createDatabaseV11(file);
    addLibrary(old);
    addWish(old);
    // Read, but not owned.
    old
      ..execute(
        "UPDATE library_items SET ownership_status = 'not_owned' "
        "WHERE id = 'lib-2'",
      )
      ..close();
    final db = await upgrade();

    // A scan of an account that is still empty.
    expect(await db.libraryItemDao.reconcileMissingFromScan("scan"), 0);
    expect(await db.wishlistDao.reconcileMissingFromScan("scan"), 0);
    expect(await db.subscriptionDao.reconcileMissingFromScan("scan"), 0);
    expect(await db.select(db.libraryItems).get(), hasLength(40));

    final waiting = await db.select(db.outboxOperations).get();
    int count(String type) =>
        waiting.where((op) => op.entityType == type).length;
    expect(count("collection"), 39);
    expect(count("scrobble"), 20);
    expect(count("wishlist"), 1);
    expect(count("subscription"), 1);
  });
}
