import "dart:io";

import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  test("reads that were never sent are queued", () async {
    final folder = await Directory.systemTemp.createTemp(
      "takion_migration_v22",
    );
    addTearDown(() => folder.delete(recursive: true));
    final file = File("${folder.path}/takion.db");

    final seed = AppDatabase.forTesting(NativeDatabase(file));
    // How version 3.1.0 left comics marked as read from a series' page.
    await seed.libraryItemDao.upsert(
      LibraryItemsCompanion.insert(
        id: "lib-7",
        userId: "local-user",
        metronIssueId: 7,
        metronSeriesId: 5,
        ownershipStatus: "not_owned",
        isRead: true,
        format: "print",
        createdAt: "2026-12-01T00:00:00.000Z",
        updatedAt: "2026-12-01T00:00:00.000Z",
      ),
    );
    await seed.customStatement("PRAGMA user_version = 22");
    await seed.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final ops = await migrated.select(migrated.outboxOperations).get();
    expect(ops.single.coalesceKey, "scrobble:7");
    expect(await migrated.libraryItemDao.reconcileMissingFromScan("scan"), 0);
  });
}
