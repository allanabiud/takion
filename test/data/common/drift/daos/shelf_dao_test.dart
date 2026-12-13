import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/core/commands/wishlist_command_service.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    for (final series in [1, 2]) {
      await db
          .into(db.metronSeries)
          .insert(
            MetronSeriesCompanion.insert(
              id: Value(series),
              name: "Series $series",
            ),
          );
      for (final number in [1, 2]) {
        final id = series * 100 + number;
        await db
            .into(db.metronIssues)
            .insert(
              MetronIssuesCompanion.insert(
                id: Value(id),
                number: "$number",
                seriesId: Value(series),
                imageUrl: Value("cover-$id"),
              ),
            );
      }
    }
    final collection = CollectionCommandService(db);
    await collection.addToCollection(issueId: 101, seriesId: 1, isRead: true);
    await collection.addToCollection(issueId: 102, seriesId: 1);
    await collection.addToCollection(issueId: 201, seriesId: 2);
    await WishlistCommandService(db).addToWishlist(issueId: 202, seriesId: 2);
  });

  tearDown(() => db.close());

  Future<List<String>> covers(Shelf shelf) =>
      db.shelfDao.watchCovers(shelf).first;

  test(
    "each shelf shows its own comics, every series before any twice",
    () async {
      final collected = await covers(Shelf.collected);
      expect(collected, hasLength(3));
      expect(collected.take(2), contains("cover-201"));
      expect(await covers(Shelf.read), ["cover-101"]);
      expect(
        await covers(Shelf.unread),
        unorderedEquals(["cover-102", "cover-201"]),
      );
      expect(await covers(Shelf.unrated), ["cover-101"]);
      expect(await covers(Shelf.wishlist), ["cover-202"]);
      expect(await covers(Shelf.favorites), isEmpty);
      expect(await covers(Shelf.subscribed), isEmpty);
    },
  );

  test("several comics of one series all count", () async {
    final collection = CollectionCommandService(db);
    await collection.addToCollection(issueId: 102, seriesId: 1, isRead: true);
    expect(
      await covers(Shelf.unrated),
      unorderedEquals(["cover-101", "cover-102"]),
    );
  });

  test("the progress of each series counts owned and read comics", () async {
    expect(await db.libraryItemDao.watchSeriesProgress().first, {
      1: (owned: 2, read: 1, unread: 1),
      2: (owned: 1, read: 0, unread: 1),
    });
  });
}
