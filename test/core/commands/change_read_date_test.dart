import "dart:convert";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/common/undated_read.dart";

void main() {
  late AppDatabase db;
  late CollectionCommandService collection;
  final today = DateTime.utc(2026, 12, 18, 20);
  final longAgo = DateTime.utc(2015, 6, 1, 12);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    collection = CollectionCommandService(db);
    await db
        .into(db.metronIssues)
        .insert(
          MetronIssuesCompanion.insert(
            id: const Value(7),
            number: "7",
            storeDate: const Value("2012-03-14"),
          ),
        );
    await collection.addToCollection(
      issueId: 7,
      seriesId: 5,
      isRead: true,
      firstReadAt: today,
    );
    await collection.scrobble(issueId: 7, dateRead: today);
  });
  tearDown(() => db.close());

  Future<List<DateTime>> queuedReads() async => [
    for (final op in await db.select(db.outboxOperations).get())
      if (op.entityType == "scrobble")
        DateTime.parse((jsonDecode(op.payloadJson) as Map)["date_read"]),
  ];
  Future<LibraryItem> item() async =>
      (await db.libraryItemDao.getByIssueId(7))!;
  Future<List<LibraryReadLog>> logs() => db.select(db.libraryReadLogs).get();
  Future<void> sendAll() => db.delete(db.outboxOperations).go();

  test("an unsent read is sent once, with the new date", () async {
    final log = (await logs()).single;
    expect(
      await collection.changeReadDate(issueId: 7, logId: log.id, to: longAgo),
      isFalse,
    );
    expect(await queuedReads(), [longAgo]);
    expect(DateTime.parse((await logs()).single.readAt), longAgo);
    expect(DateTime.parse((await item()).firstReadAt!), longAgo);
  });

  test("an unknown date is sent as the release date, and can be set", () async {
    final log = (await logs()).single;
    await collection.changeReadDate(issueId: 7, logId: log.id, to: null);
    final sent = (await queuedReads()).single;
    expect(sent, undatedReadTime(DateTime(2012, 3, 14)));
    expect(isUndatedRead(sent), isTrue);
    expect(await logs(), isEmpty);
    expect((await item()).isRead, isTrue);
    expect((await item()).firstReadAt, isNull);

    await collection.changeReadDate(issueId: 7, logId: null, to: longAgo);
    expect(await queuedReads(), [longAgo]);
  });

  test("a read that was sent stays corrected after a sync", () async {
    await sendAll();
    final log = (await logs()).single;
    expect(
      await collection.changeReadDate(issueId: 7, logId: log.id, to: longAgo),
      isTrue,
    );
    expect(await queuedReads(), [longAgo]);
    final isHidden = await db.readLogDao.hiddenMetronReads();
    expect(isHidden("lib-7", today), isTrue);
    expect(isHidden("lib-7", longAgo), isFalse);
  });

  test("another read is sent as well, and can be deleted", () async {
    await collection.scrobble(issueId: 7, dateRead: longAgo, isAnother: true);
    expect((await queuedReads()).toSet(), {today, longAgo});

    final another = (await logs()).singleWhere(
      (log) => DateTime.parse(log.readAt) == longAgo,
    );
    await collection.changeReadDate(issueId: 7, logId: another.id, to: null);
    expect(await queuedReads(), [today]);
    expect(DateTime.parse((await logs()).single.readAt), today);
  });

  test("undo takes back every read of the comic", () async {
    final undo = IssueUndoService(db);
    final before = await undo.capture(7);
    await collection.scrobble(issueId: 7, dateRead: longAgo, isAnother: true);
    expect(await undo.restore(before), isTrue);
    expect(await queuedReads(), [today]);
  });

  test("marking as unread forgets the old date", () async {
    await collection.addToCollection(issueId: 7, seriesId: 5);
    expect((await item()).firstReadAt, isNull);
  });
}
