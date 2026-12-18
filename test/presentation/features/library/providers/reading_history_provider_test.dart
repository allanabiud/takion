import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/presentation/features/library/providers/reading_history_provider.dart";

void main() {
  test("lists each session, and none of a removed comic", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(readingHistoryProvider, (_, _) {});
    Future<List<ReadingHistoryEntry>> history() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return container.read(readingHistoryProvider).requireValue;
    }

    final collection = CollectionCommandService(db);
    await db.metronEntityDao.upsertSeriesStub(5, "Saga");
    for (final issue in [1, 2]) {
      await collection.addToCollection(issueId: issue, seriesId: 5);
      await collection.scrobble(
        issueId: issue,
        dateRead: DateTime.utc(2026, 9, issue, 12),
      );
    }
    await collection.scrobble(issueId: 1, dateRead: DateTime.utc(2026, 9, 5));
    var entries = await history();
    expect(entries.map((e) => e.issueId), [1, 2, 1]);
    expect(entries.map((e) => e.seriesName).toSet(), {"Saga"});
    expect(entries.every((e) => !e.readAt!.isUtc && e.isCollected), isTrue);

    await collection.removeFromCollection(issueId: 1);
    entries = await history();
    expect(entries.map((e) => e.issueId), [2]);

    // One without a date comes last, not on the day it was marked.
    await collection.addToCollection(issueId: 3, seriesId: 5, isRead: true);
    entries = await history();
    expect(entries.map((e) => e.issueId), [2, 3]);
    expect(entries.last.readAt, isNull);
  });
}
