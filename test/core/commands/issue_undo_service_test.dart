import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;
  late CollectionCommandService collection;
  late WishlistCommandService wishlist;
  late IssueUndoService undo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    collection = CollectionCommandService(db);
    wishlist = WishlistCommandService(db);
    undo = IssueUndoService(db);
  });
  tearDown(() => db.close());

  /// A comic Metron already has, with nothing left to send.
  Future<void> addSyncedComic() async {
    await collection.addToCollection(
      issueId: 1,
      seriesId: 10,
      pricePaid: 4.99,
      conditionGrade: "9.8",
      notes: "Signed",
    );
    await db.libraryItemDao.upsert(
      (await db.libraryItemDao.getByIssueId(1))!
          .copyWith(metronCollectionId: const Value(99), syncStatus: "synced")
          .toCompanion(false),
    );
    await db.delete(db.outboxOperations).go();
  }

  Future<List<OutboxOperation>> queued() =>
      db.select(db.outboxOperations).get();

  test("undoing a removal brings back every detail", () async {
    await addSyncedComic();
    final before = await undo.capture(1);
    await collection.removeFromCollection(issueId: 1);

    expect(await undo.restore(before), isTrue);

    final item = (await db.libraryItemDao.getByIssueId(1))!;
    expect(item.pricePaid, 4.99);
    expect(item.conditionGrade, "9.8");
    expect(item.notes, "Signed");
    expect(item.metronCollectionId, 99);
    expect(await queued(), isEmpty);
  });

  test("undoing a move to the wishlist keeps the comic owned", () async {
    await addSyncedComic();
    final before = await undo.capture(1);
    await wishlist.addToWishlist(issueId: 1, seriesId: 10);

    expect(await undo.restore(before), isTrue);

    expect((await db.libraryItemDao.getByIssueId(1))!.ownershipStatus, "owned");
    expect(await db.wishlistDao.getByIssueId(1), isNull);
    expect(await queued(), isEmpty);
  });

  test("undoing a read withdraws it before Metron sees it", () async {
    await addSyncedComic();
    final before = await undo.capture(1);
    await collection.scrobble(issueId: 1, dateRead: DateTime.utc(2026, 9, 12));
    await undo.hold(1);

    expect(await db.outboxDao.claimNextReady(accountId: "local-user"), isNull);
    expect(await undo.restore(before), isTrue);

    expect((await db.libraryItemDao.getByIssueId(1))!.isRead, isFalse);
    expect(await db.select(db.libraryReadLogs).get(), isEmpty);
    expect(await queued(), isEmpty);
  });

  test("a held change is sent once the wait is over", () async {
    await collection.addToCollection(issueId: 1, seriesId: 10);
    await undo.hold(1);

    final sendAt = (await db.outboxDao.nextSendTime("local-user"))!;
    expect(sendAt.isAfter(DateTime.now()), isTrue);
    expect(
      await db.outboxDao.claimNextReady(
        accountId: "local-user",
        now: DateTime.now().add(IssueUndoService.holdTime),
      ),
      isNotNull,
    );
  });

  test("a change that was already sent is left alone", () async {
    await addSyncedComic();
    final before = await undo.capture(1);
    await collection.removeFromCollection(issueId: 1);
    final op = (await db.outboxDao.claimNextReady(accountId: "local-user"))!;
    await db.outboxDao.markDone(op.id);

    expect(await undo.restore(before), isFalse);
    expect(await db.libraryItemDao.getByIssueId(1), isNull);
  });

  test("Drive backup is not told that restored data was deleted", () async {
    await collection.addToCollection(issueId: 1, seriesId: 10);
    final before = await undo.capture(1);
    await collection.removeFromCollection(issueId: 1);
    expect(await db.syncMetaDao.get("delete:library_items:lib-1"), isNotNull);

    await undo.restore(before);
    expect(await db.syncMetaDao.get("delete:library_items:lib-1"), isNull);
  });

  test("knows when Metron has the read", () async {
    await addSyncedComic();
    await collection.scrobble(issueId: 1, dateRead: DateTime.utc(2026, 9, 12));
    expect((await undo.capture(1)).isReadOnMetron, isFalse);

    final op = (await db.outboxDao.claimNextReady(accountId: "local-user"))!;
    await db.outboxDao.markDone(op.id);
    expect((await undo.capture(1)).isReadOnMetron, isTrue);
  });
}
