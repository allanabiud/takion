import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test("names the comic or series of every waiting change", () async {
    await db
        .into(db.metronSeries)
        .insert(
          MetronSeriesCompanion.insert(id: const Value(10), name: "Saga"),
        );
    await db
        .into(db.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: const Value(1),
            seriesId: const Value(10),
            number: "7",
          ),
        );
    await CollectionCommandService(
      db,
    ).addToCollection(issueId: 1, seriesId: 10);
    await WishlistCommandService(db).addToWishlist(issueId: 999, seriesId: 99);

    final queue = await db.outboxDao.watchQueue().first;
    expect(queue.map((change) => change.name), ["Saga #7", null]);

    await db.delete(db.outboxOperations).go();
    expect(await db.outboxDao.watchQueue().first, isEmpty);
  });
}
