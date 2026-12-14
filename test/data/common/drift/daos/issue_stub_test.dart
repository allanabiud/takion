import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  test("a brief mention of an issue does not erase what is known", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.metronEntityDao.upsertIssue(
      const MetronIssuesCompanion(
        id: Value(1),
        number: Value("1"),
        seriesId: Value(5),
        imageUrl: Value("https://example.com/1.jpg"),
        storeDate: Value("2026-09-09"),
        isFullyHydrated: Value(true),
      ),
    );

    await db.metronEntityDao.upsertIssueStub(1, null, "1", null);

    final issue = (await db.metronEntityDao.getIssue(1))!;
    expect(issue.seriesId, 5);
    expect(issue.imageUrl, isNotNull);
    expect(issue.storeDate, "2026-09-09");
    expect(issue.isFullyHydrated, isTrue);
  });
}
