import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/core/network/dio_client.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/presentation/providers/home_widget_actions.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        dioProvider.overrideWith((ref) => throw StateError("Asked Metron")),
      ],
    );
    await db
        .into(db.metronSeries)
        .insert(MetronSeriesCompanion.insert(id: const Value(1), name: "Saga"));
    for (final id in [11, 12]) {
      await db
          .into(db.metronIssues)
          .insert(
            MetronIssuesCompanion.insert(
              id: Value(id),
              number: "${id - 10}",
              seriesId: const Value(1),
            ),
          );
    }
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<List<LibraryReadLog>> reads() => db.select(db.libraryReadLogs).get();

  test("marks an owned comic as read once, and keeps it owned", () async {
    await CollectionCommandService(
      db,
    ).addToCollection(issueId: 11, seriesId: 1);
    await markReadFromWidget(container, 11);
    await markReadFromWidget(container, 11);

    final item = await db.libraryItemDao.getByIssueId(11);
    expect((item?.isRead, item?.ownershipStatus), (true, "owned"));
    expect(await reads(), hasLength(1));
  });

  test("waits before it is sent, so it can be marked unread", () async {
    final before = DateTime.now().toUtc();
    await markReadFromWidget(container, 12);

    final item = await db.libraryItemDao.getByIssueId(12);
    expect(item?.isRead, isTrue);
    expect(item?.ownershipStatus, isNot("owned"));
    final operations = await db.select(db.outboxOperations).get();
    final scrobble = operations.singleWhere(
      (operation) => operation.entityType == OutboxEntityType.scrobble,
    );
    expect(
      scrobble.notBefore!.difference(before),
      greaterThan(const Duration(minutes: 4)),
    );
  });

  test("leaves a comic alone that is not stored", () async {
    await markReadFromWidget(container, 99);
    expect(await reads(), isEmpty);
  });
}
