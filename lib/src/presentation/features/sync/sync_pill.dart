import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/session/session_coordinator.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/data/common/drift/daos/outbox_dao.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/providers/rate_limit_status_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// What the app is doing with the user's data, most important first.
typedef SyncSummary = ({
  IconData? icon,
  String label,
  String detail,
  bool isBusy,
  bool needsAttention,
  double? progress,
});

final syncSummaryProvider = Provider.autoDispose<SyncSummary>((ref) {
  final sync =
      ref.watch(metronSyncStateProvider).value ??
      ref.watch(metronSyncManagerProvider).currentState;
  final waiting = ref.watch(pendingOfflineWritesCountProvider).value ?? 0;
  final failed = ref.watch(failedOfflineWritesCountProvider).value ?? 0;
  final migration = ref.watch(migrationProgressProvider).value;
  final isOffline =
      ref.watch(connectivityStatusProvider).value ==
      AppConnectivityStatus.offline;
  final isBackingUp = ref.watch(
    driveSyncProvider.select((state) => state.isSyncing),
  );
  final changes = waiting == 1 ? "1 change" : "$waiting changes";

  SyncSummary busy(String label, String detail, [double? progress]) => (
    icon: null,
    label: label,
    detail: detail,
    isBusy: true,
    needsAttention: false,
    progress: progress,
  );
  SyncSummary idle(
    IconData icon,
    String label,
    String detail, {
    bool needsAttention = false,
  }) => (
    icon: icon,
    label: label,
    detail: detail,
    isBusy: false,
    needsAttention: needsAttention,
    progress: null,
  );

  if (migration != null && migration.isMigrating) {
    return busy(
      "Moving",
      migration.currentStep ?? "Moving your library to Metron",
      migration.progressFraction,
    );
  }
  if (isOffline) {
    return idle(
      Icons.cloud_off_outlined,
      "Offline",
      waiting == 0
          ? "You can keep using the app. It syncs when you are back online."
          : "$changes will be sent when you are back online.",
      needsAttention: true,
    );
  }
  if (sync.isSyncing) {
    final isLimited = ref.watch(
      rateLimitStatusProvider.select((state) => state.burstRemaining <= 0),
    );
    return busy(
      "Syncing",
      isLimited
          ? "Waiting for Metron's request limit. This continues by itself."
          : sync.currentPhase ?? "Syncing with Metron",
    );
  }
  if (isBackingUp) return busy("Backing up", "Backing up to Google Drive");
  if (failed > 0) {
    return idle(
      Icons.sync_problem,
      "$failed not sent",
      "Metron did not accept ${failed == 1 ? 'a change' : 'some changes'}. "
          "${failed == 1 ? 'It is' : 'They are'} still saved on this phone.",
      needsAttention: true,
    );
  }
  if (waiting > 0) {
    return idle(
      Icons.cloud_upload_outlined,
      "$waiting to send",
      "$changes will be sent to Metron shortly.",
    );
  }
  if (sync.hasError) {
    return idle(
      Icons.sync_problem,
      "Not synced",
      "The last sync did not finish. Your data on this phone is safe.",
      needsAttention: true,
    );
  }
  return idle(
    Icons.cloud_done_outlined,
    "Synced",
    "Everything is saved on Metron.",
  );
});

/// Shows the sync state in the header and opens the details. It takes the
/// place of banners, so a sync never moves the page.
class SyncPill extends ConsumerWidget {
  const SyncPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(syncSummaryProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (fill, color) = summary.needsAttention
        ? (colors.errorContainer, colors.onErrorContainer)
        : (colors.surfaceContainerHigh, colors.onSurfaceVariant);
    // The title comes first where there is little room.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showLabel = MediaQuery.sizeOf(context).width / scale >= 350;

    return Semantics(
      button: true,
      label: "Sync: ${summary.label}",
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
        child: InkWell(
          onTap: () => showSyncSheet(context),
          child: AnimatedSize(
            duration: AppMotion.of(context, AppMotion.standardDuration),
            curve: AppMotion.standard,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: showLabel ? 12 : 8,
                vertical: 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (summary.isBusy)
                    StarLoader.small(size: 18, color: colors.primary)
                  else
                    Icon(
                      summary.icon,
                      size: 18,
                      color: summary.needsAttention ? color : colors.primary,
                    ),
                  if (showLabel)
                    Text(
                      summary.label,
                      style: theme.textTheme.labelLarge?.copyWith(color: color),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _syncQueueProvider = StreamProvider.autoDispose<List<QueuedChange>>(
  (ref) => ref.watch(driftDatabaseProvider).outboxDao.watchQueue(),
);

void showSyncSheet(BuildContext context) {
  TakionBottomSheet.show<void>(
    context: context,
    title: "Sync",
    child: const _SyncSheet(),
  );
}

class _SyncSheet extends ConsumerWidget {
  const _SyncSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summary = ref.watch(syncSummaryProvider);
    final queue = ref.watch(_syncQueueProvider).value ?? const [];

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(summary.detail, style: theme.textTheme.bodyLarge),
          if (summary.progress case final progress?) ...[
            const SizedBox(height: 12),
            WavyProgress(value: progress),
          ],
          if (queue.isNotEmpty) ...[
            const SizedBox(height: 20),
            for (final (i, change) in queue.indexed)
              GroupedSurface(
                isFirst: i == 0,
                isLast: i == queue.length - 1,
                horizontalMargin: 0,
                child: ListTile(
                  leading: Icon(
                    _icon(change),
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(change.name ?? "A comic"),
                  subtitle: Text(_describe(change)),
                ),
              ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: summary.isBusy
                ? null
                : () => ref
                      .read(sessionCoordinatorProvider)
                      .syncMetronIfNeeded(forceFullSync: true),
            icon: summary.isBusy
                ? const StarLoader.small()
                : const Icon(Icons.sync),
            label: Text(summary.isBusy ? summary.label : "Sync now"),
          ),
        ],
      ),
    );
  }

  static IconData _icon(QueuedChange change) => switch (change.entityType) {
    OutboxEntityType.collection => Icons.inventory_2_outlined,
    OutboxEntityType.scrobble => Icons.bookmark_added_outlined,
    OutboxEntityType.wishlist => Icons.turned_in_not,
    _ => Icons.notifications_outlined,
  };

  static String _describe(QueuedChange change) {
    final isRemoval = change.operation == OutboxOperationType.delete;
    final what = switch (change.entityType) {
      OutboxEntityType.collection when isRemoval => "Remove from collection",
      OutboxEntityType.collection
          when change.operation == OutboxOperationType.patch =>
        "Change rating",
      OutboxEntityType.collection => "Add to collection",
      OutboxEntityType.scrobble => "Mark as read",
      OutboxEntityType.wishlist when isRemoval => "Remove from wishlist",
      OutboxEntityType.wishlist => "Wishlist",
      _ when isRemoval => "Unsubscribe",
      _ => "Subscribe",
    };
    return switch (change.state) {
      OutboxState.blocked || OutboxState.conflict => "$what, not accepted",
      OutboxState.running => "$what, sending now",
      OutboxState.retry => "$what, will try again",
      _ => what,
    };
  }
}
