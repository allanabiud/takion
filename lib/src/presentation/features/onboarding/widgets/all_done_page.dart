import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/presentation/features/library/providers/shelf_covers_provider.dart";
import "package:takion/src/presentation/features/onboarding/widgets/cover_wall.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_counts.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// Fetches the library. It goes on in the background, so there is no need to
/// wait here.
class AllDonePage extends ConsumerStatefulWidget {
  const AllDonePage({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  ConsumerState<AllDonePage> createState() => _AllDonePageState();
}

class _AllDonePageState extends ConsumerState<AllDonePage> {
  /// Until the sync that was started here has ended.
  bool _isFetching = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(metronConnectionProvider).value == true) {
      _isFetching = true;
      _fetch();
    }
  }

  Future<void> _fetch() async {
    try {
      await ref.read(metronSyncManagerProvider).syncAll();
    } finally {
      if (mounted) setState(() => _isFetching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isConnected = ref.watch(metronConnectionProvider).value == true;
    final sync =
        ref.watch(metronSyncStateProvider).value ?? const MetronSyncState();
    final isSyncing = isConnected && (_isFetching || sync.isSyncing);

    final phase = isSyncing ? (sync.currentPhase ?? "").toLowerCase() : "";
    final rows = [
      (
        icon: OnboardingIcon(
          Icons.inventory_2,
          color: colors.primaryContainer,
          foreground: colors.onPrimaryContainer,
        ),
        title: "Collection",
        count: math.max(
          sync.collectionItemsSynced,
          ref.watch(onboardingOwnedCountProvider).value ?? 0,
        ),
        isActive: phase.contains("collection"),
      ),
      (
        icon: const OnboardingIcon(Icons.notifications),
        title: "Subscriptions",
        count: math.max(
          sync.pullListSeriesSynced,
          ref.watch(activeSubscriptionsCountProvider),
        ),
        isActive: phase.contains("pull list"),
      ),
      (
        icon: const OnboardingIcon(Icons.bookmark),
        title: "Wishlist",
        count: math.max(
          sync.wishlistItemsSynced,
          ref.watch(onboardingWishlistCountProvider).value ?? 0,
        ),
        isActive: phase.contains("wishlist"),
      ),
    ];
    final content = isConnected
        ? Column(
            children: [
              for (final (i, row) in rows.indexed)
                OnboardingRow(
                  isFirst: i == 0,
                  isLast: i == rows.length - 1,
                  leading: row.icon,
                  title: row.title,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      if (row.isActive) StarLoader.small(color: colors.primary),
                      _Count(row.count, isWaiting: isSyncing && !row.isActive),
                    ],
                  ),
                ),
            ],
          )
        : null;

    if (isSyncing) {
      return OnboardingPageScaffold(
        key: const ValueKey("syncing"),
        hasProgress: false,
        hero: OnboardingBadge(
          color: colors.primaryContainer,
          child: StarLoader(size: 92, color: colors.onPrimaryContainer),
        ),
        title: const TextSpan(text: "Getting your library"),
        subtitle:
            "It can take a few minutes. You can look around in the meantime.",
        content: content,
        actions: OnboardingActions(
          label: "Go to Takion",
          onPressed: widget.onFinish,
          isQuiet: true,
        ),
      );
    }

    final covers = {
      ...?ref.watch(shelfCoversProvider(Shelf.subscribed)).value,
      ...?ref.watch(shelfCoversProvider(Shelf.collected)).value,
    };
    return OnboardingPageScaffold(
      key: const ValueKey("done"),
      hasProgress: false,
      wall: CoverWall(urls: covers.toList()),
      title: const TextSpan(text: "You are all set"),
      subtitle: !isConnected
          ? "Connect to Metron later to get your library."
          : sync.hasError
          ? "Some of your library could not be fetched. Takion tries again "
                "later."
          : "Your library is here and up to date.",
      content: content,
      actions: OnboardingActions(
        label: "Open Takion",
        onPressed: widget.onFinish,
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.value, {required this.isWaiting});

  final int value;
  final bool isWaiting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedCounterText(
      value: value,
      style: theme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.bold,
        color: isWaiting && value == 0
            ? theme.colorScheme.onSurfaceVariant
            : theme.colorScheme.primary,
      ),
    );
  }
}
