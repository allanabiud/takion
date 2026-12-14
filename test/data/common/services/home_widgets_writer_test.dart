import "dart:convert";
import "dart:io";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_cache_manager/flutter_cache_manager.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/services/home_widgets_writer.dart";

void main() {
  // A Sunday, which is the first day of a week of comics.
  final now = DateTime(2026, 12, 13, 12);
  late AppDatabase db;
  late Directory folder;
  late List<String> requested;
  late HomeWidgetsWriter writer;

  Future<void> addIssue(
    int id, {
    required int seriesId,
    required String number,
    String? storeDate,
    String? image,
  }) => db
      .into(db.metronIssues)
      .insert(
        MetronIssuesCompanion.insert(
          id: Value(id),
          number: number,
          seriesId: Value(seriesId),
          storeDate: Value(storeDate),
          imageUrl: Value(image),
        ),
      );

  Future<Map<String, dynamic>> read() async =>
      jsonDecode(await File("${folder.path}/data.json").readAsString())
          as Map<String, dynamic>;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final parent = Directory.systemTemp.createTempSync("takion_widgets");
    folder = Directory("${parent.path}/widgets");
    requested = [];
    final picture = File("${parent.path}/source")..writeAsStringSync("cover");
    writer = HomeWidgetsWriter(
      db,
      folder: () async => folder,
      fetchCover: (url) async {
        requested.add(url);
        if (url.contains("gone")) {
          throw const HttpExceptionWithStatus(404, "gone");
        }
        return picture;
      },
    );
    for (final (id, name) in [(1, "Saga"), (2, "Daredevil")]) {
      await db
          .into(db.metronSeries)
          .insert(MetronSeriesCompanion.insert(id: Value(id), name: name));
    }
  });

  tearDown(() async {
    await db.close();
    await folder.parent.delete(recursive: true);
  });

  test("pulls are kept for each week, with covers for the next two", () async {
    await addIssue(
      11,
      seriesId: 1,
      number: "1",
      storeDate: "2026-12-16",
      image: "a.jpg",
    );
    await addIssue(
      12,
      seriesId: 1,
      number: "2",
      storeDate: "2026-12-30",
      image: "b.jpg",
    );
    await PullListCommandService(db).subscribe(seriesId: 1);

    expect(await writer.write(now: now), isTrue);
    final weeks = (await read())["weeks"] as List;
    expect(weeks.map((week) => (week as Map)["from"]), [
      "2026-12-13",
      "2026-12-20",
      "2026-12-27",
      "2027-01-03",
    ]);
    expect(weeks.map((week) => (week as Map)["count"]), [1, 0, 1, 0]);
    final pull = ((weeks.first as Map)["pulls"] as List).single as Map;
    expect((pull["series"], pull["number"]), ("Saga", "1"));
    expect(File(pull["cover"] as String).readAsStringSync(), "cover");
    expect(requested, ["a.jpg"]);

    // Nothing new: the widgets are left alone and nothing is fetched again.
    expect(await writer.write(now: now), isFalse);
    expect(requested, ["a.jpg"]);

    // Covers that are no longer shown do not pile up.
    await writer.write(now: DateTime(2027, 2));
    expect(Directory("${folder.path}/covers").listSync(), isEmpty);
  });

  test("a cover that does not exist is asked for once", () async {
    await addIssue(
      11,
      seriesId: 1,
      number: "1",
      storeDate: "2026-12-16",
      image: "gone.jpg",
    );
    await PullListCommandService(db).subscribe(seriesId: 1);
    await writer.write(now: now);
    await writer.write(now: now);
    expect(requested, ["gone.jpg"]);
  });

  test("next is the comic after the last one read", () async {
    for (final (id, number) in [(11, "1"), (12, "2"), (13, "10"), (14, "3")]) {
      await addIssue(id, seriesId: 1, number: number);
    }
    await addIssue(21, seriesId: 2, number: "5");
    final collection = CollectionCommandService(db);
    Future<void> add(int issue, int series, String? readAt) async {
      await collection.addToCollection(
        issueId: issue,
        seriesId: series,
        isRead: readAt != null,
      );
      await (db.update(db.libraryItems)
            ..where((t) => t.metronIssueId.equals(issue)))
          .write(LibraryItemsCompanion(firstReadAt: Value(readAt)));
    }

    // Daredevil was read later, but has nothing after it.
    await add(21, 2, "2026-12-12T10:00:00.000");
    await add(11, 1, "2026-12-10T10:00:00.000");
    await add(12, 1, "2026-12-11T10:00:00.000");
    await writer.write(now: now);
    expect(((await read())["next"] as Map)["id"], 14);

    await add(14, 1, "2026-12-12T11:00:00.000");
    await writer.write(now: now);
    expect(((await read())["next"] as Map)["id"], 13);

    // It stays with the series when a comic was read without owning it.
    await add(21, 2, "2026-12-12T12:00:00.000");
    await add(13, 1, "2026-12-12T13:00:00.000");
    await (db.update(
      db.libraryItems,
    )..where((t) => t.metronIssueId.equals(13))).write(
      const LibraryItemsCompanion(ownershipStatus: Value("not_owned")),
    );
    await addIssue(15, seriesId: 1, number: "11");
    await writer.write(now: now);
    expect(((await read())["next"] as Map)["id"], 15);
  });

  test("the streak ends with the last day something was read", () async {
    final collection = CollectionCommandService(db);
    for (final (index, day) in [8, 10, 11, 12].indexed) {
      await collection.addToCollection(
        issueId: 30 + index,
        seriesId: 1,
        isRead: true,
      );
      final id = "lib-${30 + index}";
      await (db.delete(
        db.libraryReadLogs,
      )..where((t) => t.collectionItemId.equals(id))).go();
      await (db.update(db.libraryItems)..where((t) => t.id.equals(id))).write(
        LibraryItemsCompanion(
          firstReadAt: Value(
            "2026-12-${day.toString().padLeft(2, "0")}T10:00:00.000",
          ),
        ),
      );
    }
    await writer.write(now: now);
    final data = await read();
    expect(data["lastRead"], "2026-12-12");
    expect(data["streak"], 3);
    expect((data["reads"] as Map)["2026-12-08"], 1);
    // Days without any are left out.
    expect(data["reads"], hasLength(4));
  });
}
