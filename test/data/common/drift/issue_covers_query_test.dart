import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> issue(int id, String? image) => db
      .into(db.metronIssues)
      .insert(
        MetronIssuesCompanion.insert(
          id: Value(id),
          number: "$id",
          imageUrl: Value(image),
        ),
      );

  test("the covers of several comics come from one query", () async {
    await issue(1, "a.jpg");
    await issue(2, null);
    await issue(3, "");
    await issue(4, "d.jpg");

    final covers = db.metronEntityDao.watchIssueCovers([1, 2, 3, 9]);
    expect(await covers.first, {1: "a.jpg"});

    final later = covers.skip(1).first;
    await (db.update(db.metronIssues)..where((t) => t.id.equals(2))).write(
      const MetronIssuesCompanion(imageUrl: Value("b.jpg")),
    );
    expect(await later, {1: "a.jpg", 2: "b.jpg"});
  });
}
