import "dart:convert";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/common/undated_read.dart";
import "package:takion/src/presentation/features/series/series_issue_bulk_actions.dart";
import "package:takion/src/presentation/providers/providers.dart"
    show driftDatabaseProvider;

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  Future<void> apply(
    WidgetTester tester,
    SeriesIssueBulkOperation operation, {
    DateTime? readAt,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [driftDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => TextButton(
                    onPressed: () => applySeriesIssueBulkAction(
                      context: dialogContext,
                      ref: ref,
                      seriesId: 10,
                      seriesName: "Saga",
                      operation: operation,
                      selectionMode: SeriesIssueSelectionMode.predefined,
                      subset: SeriesIssueSubset.all,
                      readAt: readAt,
                      issues: [
                        for (final id in [1, 2])
                          SeriesIssueBulkCandidate(
                            issueId: id,
                            orderIndex: id,
                            issueNumber: "$id",
                          ),
                      ],
                    ),
                    child: const Text("apply"),
                  ),
                ),
                child: const Text("open"),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text("open"));
    await settle(tester);
    await tester.tap(find.text("apply"));
    await settle(tester);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    await tester.runAsync(db.close);
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> seedOnMetron(WidgetTester tester) => tester.runAsync(
    () => db.libraryItemDao.upsert(
      LibraryItemsCompanion.insert(
        id: "lib-1",
        userId: "local-user",
        metronIssueId: 1,
        metronSeriesId: 10,
        ownershipStatus: "owned",
        isRead: true,
        rating: const Value(4),
        metronCollectionId: const Value(901),
        format: "print",
        createdAt: "2026-01-01T00:00:00.000Z",
        updatedAt: "2026-01-01T00:00:00.000Z",
      ),
    ),
  );

  testWidgets("comics read on an unknown date are sent and outlast a scan", (
    tester,
  ) async {
    await apply(tester, SeriesIssueBulkOperation.markAsRead);
    expect(find.text("2 comics marked as read"), findsOneWidget);
    await tester.runAsync(() async {
      expect(await db.libraryItemDao.reconcileMissingFromScan("scan"), 0);
      for (final id in [1, 2]) {
        final item = (await db.libraryItemDao.getByIssueId(id))!;
        expect(item.isRead, isTrue);
        expect(item.ownershipStatus, "not_owned");
        expect(item.firstReadAt, isNull);
      }
      expect(await db.select(db.libraryReadLogs).get(), isEmpty);
      final ops = await db.select(db.outboxOperations).get();
      expect(ops.map((op) => op.entityType), ["scrobble", "scrobble"]);
      for (final op in ops) {
        final date = (jsonDecode(op.payloadJson) as Map)["date_read"] as String;
        expect(isUndatedRead(DateTime.parse(date)), isTrue);
      }
    });

    await tester.tap(find.text("Undo"));
    await settle(tester);
    await tester.runAsync(() async {
      expect(await db.select(db.libraryItems).get(), isEmpty);
      expect(await db.select(db.outboxOperations).get(), isEmpty);
    });
    await closeApp(tester);
  });

  testWidgets("comics can be marked as read on a chosen date", (tester) async {
    final day = DateTime.utc(2020, 5, 4, 12);
    await apply(tester, SeriesIssueBulkOperation.markAsRead, readAt: day);
    await tester.runAsync(() async {
      final logs = await db.select(db.libraryReadLogs).get();
      expect(logs.map((log) => DateTime.parse(log.readAt)), [day, day]);
      final events = await db.select(db.activityEvents).get();
      expect(events.map((event) => DateTime.parse(event.timestamp)).toSet(), {
        day,
      });
    });
    await closeApp(tester);
  });

  testWidgets("removing comics keeps that they were read, and the rating", (
    tester,
  ) async {
    await seedOnMetron(tester);
    await apply(tester, SeriesIssueBulkOperation.removeFromCollection);
    await tester.runAsync(() async {
      final item = (await db.libraryItemDao.getByIssueId(1))!;
      expect(item.ownershipStatus, "not_owned");
      expect(item.isRead, isTrue);
      expect(item.rating, 4);
      expect(item.metronCollectionId, 901);
      expect(await db.libraryItemDao.getByIssueId(2), isNull);
    });
    await closeApp(tester);
  });

  testWidgets("adding comics is sent to Metron", (tester) async {
    await seedOnMetron(tester);
    await apply(tester, SeriesIssueBulkOperation.addToCollection);
    await tester.runAsync(() async {
      final ops = await db.select(db.outboxOperations).get();
      expect(ops.single.coalesceKey, "collection:lib-2");
      expect(
        (await db.libraryItemDao.getByIssueId(1))!.metronCollectionId,
        901,
      );
    });
    await closeApp(tester);
  });
}
