import "package:drift/drift.dart" hide isNotNull, isNull;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/collection/analytics/collection_analytics_engine.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;
  late CollectionAnalyticsEngine engine;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    engine = CollectionAnalyticsEngine(db);
  });

  tearDown(() async {
    await db.close();
  });

  Value<String> present(String? value) =>
      value == null ? const Value.absent() : Value(value);

  Value<double> presentDouble(double? value) =>
      value == null ? const Value.absent() : Value(value);

  Future<void> insertLibraryItem({
    required int issueId,
    int? seriesId,
    bool isRead = false,
    String ownershipStatus = "owned",
    String? firstReadAt,
    double? pricePaid,
    int quantityOwned = 1,
    String? acquiredOn,
    String? purchaseDate,
  }) {
    return db.libraryItemDao.upsert(
      LibraryItemsCompanion.insert(
        id: "lib-$issueId",
        userId: "local-user",
        metronIssueId: issueId,
        metronSeriesId: seriesId ?? 0,
        ownershipStatus: ownershipStatus,
        isRead: isRead,
        format: "PRINT",
        createdAt: "2026-01-01T00:00:00.000Z",
        updatedAt: "2026-01-01T00:00:00.000Z",
        firstReadAt: present(firstReadAt),
        pricePaid: presentDouble(pricePaid),
        quantityOwned: Value(quantityOwned),
        acquiredOn: present(acquiredOn),
        purchaseDate: present(purchaseDate),
      ),
    );
  }

  test("collection totals count owned, read and unsent-removed items "
      "correctly", () async {
    for (final (id, price, coverDate, storeDate) in [
      (1, "3.99", "1986-09-01", null),
      (2, "not a price", null, "2024-05-01"),
      (3, "5.00", "0001-01-01", null),
    ]) {
      await db
          .into(db.metronIssues)
          .insert(
            MetronIssuesCompanion.insert(
              id: Value(id),
              number: "$id",
              price: Value(price),
              coverDate: Value(coverDate),
              storeDate: Value(storeDate),
            ),
          );
    }
    await insertLibraryItem(issueId: 1, quantityOwned: 2, isRead: true);
    await insertLibraryItem(issueId: 2);
    await insertLibraryItem(issueId: 3, pricePaid: 1);
    await insertLibraryItem(
      issueId: 4,
      ownershipStatus: "not_owned",
      isRead: true,
      pricePaid: 100,
    );
    await insertLibraryItem(issueId: 5, pricePaid: 100);
    await db.libraryItemDao.applyOptimisticDelete("lib-5");
    await db.customStatement(
      "UPDATE library_items SET rating = 4, format = 'digital' "
      "WHERE id = 'lib-1'",
    );

    final stats = await engine.watchCollectionStats().first;

    expect(stats.totalItems, 3);
    expect(stats.totalQuantity, 4);
    expect(stats.totalValue, r"$8.98");
    expect(stats.readCount, 2);
    expect(stats.unreadCount, 2);
    expect(stats.unratedCount, 1);
    expect(stats.ratingCount, 1);
    expect(stats.averageRating, 4);
    expect(stats.coverYearOldest, 1986);
    expect(stats.coverYearNewest, 2024);
    expect(
      {for (final f in stats.byFormat) f.bookFormat: f.count},
      {"PRINT": 2, "DIGITAL": 2},
    );
  });
}
