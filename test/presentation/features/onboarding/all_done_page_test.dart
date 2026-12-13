import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/presentation/features/library/providers/shelf_covers_provider.dart";
import "package:takion/src/presentation/features/onboarding/widgets/all_done_page.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_counts.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

void main() {
  Future<void> pumpPage(
    WidgetTester tester,
    MetronSyncState state, {
    VoidCallback? onFinish,
    bool isConnected = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metronConnectionProvider.overrideWith(
            (ref) => Future.value(isConnected),
          ),
          metronSyncStateProvider.overrideWith((ref) => Stream.value(state)),
          activeSubscriptionsCountProvider.overrideWithValue(0),
          onboardingOwnedCountProvider.overrideWith((ref) => Stream.value(0)),
          onboardingWishlistCountProvider.overrideWith(
            (ref) => Stream.value(0),
          ),
          shelfCoversProvider.overrideWith((ref, shelf) => Stream.value([])),
        ],
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              disableAnimations: true,
            ),
            child: Scaffold(body: AllDonePage(onFinish: onFinish ?? () {})),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("lets people into the app while the library is fetched", (
    tester,
  ) async {
    var finished = false;
    await pumpPage(
      tester,
      const MetronSyncState(
        status: SyncStatus.syncing,
        currentPhase: "Syncing collection",
        collectionItemsSynced: 42,
      ),
      onFinish: () => finished = true,
    );

    expect(find.text("Getting your library"), findsOneWidget);
    expect(find.text("42"), findsOneWidget);
    await tester.tap(find.text("Go to Takion"));
    expect(finished, isTrue);
  });

  testWidgets("shows what was fetched when the sync is done", (tester) async {
    var finished = false;
    await pumpPage(
      tester,
      const MetronSyncState(
        status: SyncStatus.success,
        collectionItemsSynced: 150,
        pullListSeriesSynced: 12,
        wishlistItemsSynced: 8,
      ),
      onFinish: () => finished = true,
    );

    expect(find.text("You are all set"), findsOneWidget);
    expect(find.text("Your library is here and up to date."), findsOneWidget);
    for (final count in ["150", "12", "8"]) {
      expect(find.text(count), findsOneWidget);
    }
    await tester.tap(find.text("Open Takion"));
    expect(finished, isTrue);
  });

  testWidgets("does not claim to be up to date after a failed sync", (
    tester,
  ) async {
    await pumpPage(tester, const MetronSyncState(status: SyncStatus.error));

    expect(find.text("You are all set"), findsOneWidget);
    expect(find.text("Your library is here and up to date."), findsNothing);
  });
}
