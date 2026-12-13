import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/network/rate_limit_interceptor.dart";
import "package:takion/src/core/sync/metron_sync_manager.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/metron_connection_settings.dart";
import "package:takion/src/presentation/providers/rate_limit_status_provider.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

class FakeRateLimitNotifier extends RateLimitNotifier {
  @override
  RateLimitState build() {
    return const RateLimitState(
      sustainedLimit: 500,
      sustainedRemaining: 480,
      sustainedReset: 3600,
      burstRemaining: 55,
    );
  }
}

class MockMetronSyncManager extends Mock implements MetronSyncManager {}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group("MetronConnectionSettings", () {
    testWidgets("renders Cloud Synchronization and API Usage when connected", (
      tester,
    ) async {
      final now = DateTime(2026, 9, 4, 1, 0);
      final syncState = MetronSyncState(
        status: SyncStatus.success,
        lastSyncedAt: now,
        collectionItemsSynced: 10,
        pullListSeriesSynced: 5,
        wishlistItemsSynced: 2,
      );

      final mockSyncManager = MockMetronSyncManager();
      when(() => mockSyncManager.currentState).thenReturn(syncState);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            driftDatabaseProvider.overrideWithValue(db),
            metronConnectionProvider.overrideWith((ref) async => true),
            metronSyncStateProvider.overrideWith(
              (ref) => Stream.value(syncState),
            ),
            metronSyncManagerProvider.overrideWithValue(mockSyncManager),
            pendingOfflineWritesCountProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            failedOfflineWritesCountProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            rateLimitStatusProvider.overrideWith(FakeRateLimitNotifier.new),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: MetronConnectionContent()),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text("Sync"), findsOneWidget);
      expect(find.text("Synced with Metron"), findsOneWidget);
      expect(find.text("Everything is sent"), findsOneWidget);
      expect(find.text("Sync now"), findsOneWidget);
      expect(find.text("API usage"), findsOneWidget);
      expect(find.text("480"), findsOneWidget);
    });

    testWidgets(
      "renders pending changes count in subtitle when pending changes exist",
      (tester) async {
        const syncState = MetronSyncState(status: SyncStatus.idle);

        final mockSyncManager = MockMetronSyncManager();
        when(() => mockSyncManager.currentState).thenReturn(syncState);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              driftDatabaseProvider.overrideWithValue(db),
              metronConnectionProvider.overrideWith((ref) async => true),
              metronSyncStateProvider.overrideWith(
                (ref) => Stream.value(syncState),
              ),
              metronSyncManagerProvider.overrideWithValue(mockSyncManager),
              pendingOfflineWritesCountProvider.overrideWith(
                (ref) => Stream.value(3),
              ),
              failedOfflineWritesCountProvider.overrideWith(
                (ref) => Stream.value(0),
              ),
              rateLimitStatusProvider.overrideWith(FakeRateLimitNotifier.new),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(child: MetronConnectionContent()),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text("3 changes to send"), findsOneWidget);
      },
    );

    testWidgets("trying again queues the refused changes", (tester) async {
      const syncState = MetronSyncState(status: SyncStatus.idle);
      final manager = MockMetronSyncManager();
      when(() => manager.currentState).thenReturn(syncState);
      when(
        () => manager.syncAll(forceFullSync: any(named: "forceFullSync")),
      ).thenAnswer((_) async => syncState);
      final now = DateTime.utc(2026, 12);
      await db.outboxDao.upsert(
        OutboxOperationsCompanion.insert(
          id: "refused",
          accountId: "local-user",
          entityType: "scrobble",
          entityLocalId: "lib-1",
          operation: "scrobble",
          payloadJson: '{"issue": 1}',
          coalesceKey: "scrobble:1",
          state: const Value(OutboxState.blocked),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            driftDatabaseProvider.overrideWithValue(db),
            metronConnectionProvider.overrideWith((ref) async => true),
            metronSyncStateProvider.overrideWith(
              (ref) => Stream.value(syncState),
            ),
            metronSyncManagerProvider.overrideWithValue(manager),
            pendingOfflineWritesCountProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            failedOfflineWritesCountProvider.overrideWith(
              (ref) => Stream.value(1),
            ),
            rateLimitStatusProvider.overrideWith(FakeRateLimitNotifier.new),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: MetronConnectionContent()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text("Try again"));
      await tester.tap(find.text("Try again"));
      await tester.pumpAndSettle();

      final change = await db.outboxDao.getById("refused");
      expect(change?.state, OutboxState.pending);
    });
  });
}
