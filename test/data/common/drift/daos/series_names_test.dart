import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<String> name(int id) async => (await (db.select(
    db.metronSeries,
  )..where((t) => t.id.equals(id))).getSingle()).name;

  test("a plain name from a list keeps a format that is known", () async {
    await db.metronEntityDao.upsertSeries(
      MetronSeriesCompanion.insert(
        id: const Value(1),
        name: "X-Men Omnibus",
        seriesTypeName: const Value("Omnibus"),
      ),
    );
    await db.metronEntityDao.upsertSeriesStubsBatch([
      MetronSeriesCompanion.insert(id: const Value(1), name: "X-Men"),
      MetronSeriesCompanion.insert(id: const Value(2), name: "X-Men"),
    ]);
    expect(await name(1), "X-Men Omnibus");
    expect(await name(2), "X-Men");
  });

  test("the wishlist shows the stored name of the series", () async {
    Future<void> wish(int id, int seriesId) => db.wishlistDao.upsert(
      WishlistItemsCompanion.insert(
        id: Value(id),
        issueId: id,
        seriesId: seriesId,
        seriesName: "Saga",
        issueNumber: "1",
        createdAt: "2026-11-10",
        updatedAt: "2026-11-10",
      ),
    );
    await db.metronEntityDao.upsertSeries(
      MetronSeriesCompanion.insert(id: const Value(1), name: "Saga TPB"),
    );
    await wish(10, 1);
    await wish(20, 2);

    final items = await db.wishlistDao.watchAll().first;
    expect(
      {for (final item in items) item.issueId: item.seriesName},
      {10: "Saga TPB", 20: "Saga"},
    );
  });
}
