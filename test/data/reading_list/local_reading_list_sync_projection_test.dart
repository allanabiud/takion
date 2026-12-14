import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/reading_list/repositories/local_reading_list_local_data_source.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";

void main() {
  late AppDatabase db;
  late LocalReadingListRepository repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = LocalReadingListLocalDataSource(db);
  });

  tearDown(() async {
    await db.close();
  });

  LocalReadingList listWithItems(List<LocalReadingListItem> items) {
    final now = DateTime.now();
    return LocalReadingList(
      id: "list-1",
      title: "Weekly Pulls",
      description: "desc",
      isOrdered: true,
      contentType: ListContentType.series,
      createdAt: now,
      updatedAt: now,
      items: items,
    );
  }

  LocalReadingListItem item(String targetId, {bool isSeries = true}) =>
      LocalReadingListItem(
        targetId: targetId,
        isSeries: isSeries,
        role: ItemRole.standard,
        isRead: false,
      );

  test(
    "createList mirrors items into reading_list_items with timestamps",
    () async {
      await repository.createList(
        listWithItems([item("series-1"), item("series-2")]),
      );

      final rows = await db.select(db.readingListItems).get();
      expect(rows, hasLength(2));
      expect(rows[0].id, "list-1:series-1");
      expect(rows[1].id, "list-1:series-2");
      expect(rows[0].listId, "list-1");
      expect(rows[0].targetId, "series-1");
      expect(rows[0].sortOrder, 0);
      expect(rows[0].createdAt, isNotNull);
      expect(rows[0].updatedAt, isNotNull);
    },
  );

  test("addItemsToList creates a new syncable row", () async {
    await repository.createList(listWithItems([item("series-1")]));
    await repository.addItemsToList("list-1", [item("series-2")]);

    final rows = await db.select(db.readingListItems).get();
    expect(rows, hasLength(2));
    expect(rows.map((r) => r.targetId).toSet(), {"series-1", "series-2"});
    expect(
      rows.firstWhere((r) => r.targetId == "series-2").updatedAt,
      isNotNull,
    );
  });

  test("leaving an item out deletes the row and records a tombstone", () async {
    await repository.createList(
      listWithItems([item("series-1"), item("series-2")]),
    );
    await repository.updateList(listWithItems([item("series-2")]));

    final rows = await db.select(db.readingListItems).get();
    expect(rows, hasLength(1));
    expect(rows.first.targetId, "series-2");

    final tombstone = await db.syncMetaDao.get(
      "delete:reading_list_items:list-1:series-1",
    );
    expect(tombstone, isNotNull);
  });

  test("a list that cannot be decoded keeps its items", () async {
    await repository.createList(
      listWithItems([item("series-1"), item("series-2")]),
    );
    await (db.update(db.readingLists)).write(
      const ReadingListsCompanion(
        itemsJson: Value("[{broken"),
        contentType: Value("unknown"),
        createdAt: Value("not a date"),
      ),
    );

    await repository.addItemsToList("list-1", [item("series-3")]);

    final list = (await repository.getAllLists()).single;
    expect(list.items.map((i) => i.targetId), [
      "series-1",
      "series-2",
      "series-3",
    ]);
  });

  test("an item is in a list once", () async {
    await repository.createList(
      listWithItems([item("series-1"), item("series-1")]),
    );
    final added = await repository.addItemsToList("list-1", [
      item("series-1"),
      item("series-2"),
      item("series-2"),
    ]);

    expect(added, 1);
    final list = await repository.getListById("list-1");
    expect(list!.items.map((i) => i.targetId), ["series-1", "series-2"]);
  });

  test("times are stored in UTC, which the backup compares", () async {
    await repository.createList(listWithItems([]));
    final row = await db.readingListDao.getById("list-1");
    expect(row!.updatedAt, endsWith("Z"));
    expect(row.createdAt, endsWith("Z"));
  });

  test("a deleted list that is imported again is not deleted later", () async {
    await repository.createList(listWithItems([item("series-1")]));
    await repository.deleteList("list-1");
    expect(await db.syncMetaDao.get("delete:reading_lists:list-1"), isNotNull);
    expect(await db.select(db.readingListItems).get(), isEmpty);

    await repository.createList(listWithItems([item("series-1")]));
    expect(await db.syncMetaDao.getByPrefix("delete:"), isEmpty);
  });

  test("names come from the stored catalog", () async {
    await db
        .into(db.metronSeries)
        .insert(
          MetronSeriesCompanion.insert(id: const Value(7), name: "Storm"),
        );
    await db
        .into(db.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: const Value(70),
            seriesId: const Value(7),
            number: "4",
          ),
        );
    await repository.createList(
      listWithItems([item("issue-70", isSeries: false), item("series-7")]),
    );

    final list = await repository.getListById("list-1");
    expect(list!.items.first.seriesName, "Storm");
    expect(list.items.first.issueNumber, "4");
    expect(list.items.last.seriesName, "Storm");
  });

  test("re-add after removal survives in the table", () async {
    await repository.createList(listWithItems([item("series-1")]));
    await repository.updateList(listWithItems([]));
    await repository.addItemsToList("list-1", [item("series-1")]);

    final rows = await db.select(db.readingListItems).get();
    expect(rows, hasLength(1));
    expect(rows.first.targetId, "series-1");
    expect(await db.syncMetaDao.getByPrefix("delete:"), isEmpty);
  });
}
