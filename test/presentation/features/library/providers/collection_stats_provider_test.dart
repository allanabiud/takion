import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/domain/entities.dart" show CollectionStats;
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  const metron = CollectionStats(
    totalItems: 50,
    totalQuantity: 60,
    totalValue: "120.00",
    readCount: 30,
    unreadCount: 20,
  );

  Future<CollectionStats> load({required bool hasLibrary}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    if (hasLibrary) {
      final collection = CollectionCommandService(db);
      await collection.addToCollection(issueId: 1, seriesId: 1, isRead: true);
      await collection.addToCollection(issueId: 2, seriesId: 1);
      await collection.addToCollection(issueId: 3, seriesId: 1);
    }
    final container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        remoteCollectionStatsProvider.overrideWith((ref) => metron),
      ],
    );
    addTearDown(container.dispose);
    CollectionStats? latest;
    container.listen(collectionStatsProvider, (_, next) => latest = next.value);
    await container.read(collectionStatsProvider.future);
    await container.read(remoteCollectionStatsProvider.future);
    await pumpEventQueue();
    return latest!;
  }

  test("the totals are those of the pages they open, not Metron's", () async {
    final stats = await load(hasLibrary: true);
    expect(stats.totalItems, 3);
    expect(stats.readCount, 1);
    expect(stats.unreadCount, 2);
    expect(stats.totalValue, r"$120.00");
  });

  test("Metron's totals stand in until the library is stored", () async {
    final stats = await load(hasLibrary: false);
    expect(stats.totalItems, 50);
    expect(stats.unreadCount, 20);
  });
}
