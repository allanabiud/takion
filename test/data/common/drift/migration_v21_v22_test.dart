import "dart:io";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late Directory tempDir;
  late File dbFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp("takion_migration_v21");
    dbFile = File("${tempDir.path}/takion.db");
  });

  tearDown(() => tempDir.delete(recursive: true));

  test("stored names get the format of the series", () async {
    const then = "2026-11-10T00:00:00.000Z";
    final seed = AppDatabase.forTesting(NativeDatabase(dbFile));

    Future<void> series(int id, String name, {String? type}) =>
        seed.metronEntityDao.upsertSeries(
          MetronSeriesCompanion.insert(
            id: Value(id),
            name: name,
            yearBegan: const Value(2024),
            seriesTypeName: Value(type),
          ),
        );
    await series(1, "Absolute Batman", type: "Single Issue");
    await series(2, "Absolute Batman", type: "Trade Paperback");
    await series(3, "Absolute Batman");
    await series(4, "Saga (2024)");
    await seed
        .into(seed.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: const Value(30),
            number: "1",
            seriesId: const Value(3),
            issueName: const Value("Absolute Batman HC (2024) #1"),
          ),
        );
    await seed.wishlistDao.upsert(
      WishlistItemsCompanion.insert(
        id: const Value(30),
        issueId: 30,
        seriesId: 3,
        seriesName: "Absolute Batman",
        issueNumber: "1",
        notes: const Value("First print"),
        createdAt: then,
        updatedAt: then,
      ),
    );
    await seed.customStatement("PRAGMA user_version = 21");
    await seed.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
    final rows = await migrated.select(migrated.metronSeries).get();
    expect(
      {for (final row in rows) row.id: row.name},
      {
        1: "Absolute Batman",
        2: "Absolute Batman TPB",
        3: "Absolute Batman HC",
        4: "Saga",
      },
    );
    final wish = (await migrated.select(migrated.wishlistItems).get()).single;
    expect(wish.seriesName, "Absolute Batman HC");
    expect(wish.notes, "First print");
    await migrated.close();
  });
}
