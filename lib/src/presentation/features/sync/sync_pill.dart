import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/constants/date_formatter.dart";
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
  if (ref.watch(openedWaitUntilProvider) case final until?) {
    final seconds = until.difference(DateTime.now()).inSeconds;
    // A moment's wait needs no word.
    if (seconds >= 3) {
      return busy(
        "Metron's limit",
        "Metron takes 20 requests a minute. What you opened loads in about "
            "$seconds seconds.",
      );
    }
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
///
/// The label is there while something happens or needs attention. Shortly
/// after, only the icon stays.
class SyncPill extends ConsumerStatefulWidget {
  const SyncPill({super.key});

  /// How long the result of a sync can be read before the label goes away.
  static const labelTime = Duration(seconds: 3);

  @override
  ConsumerState<SyncPill> createState() => _SyncPillState();
}

class _SyncPillState extends ConsumerState<SyncPill> {
  Timer? _timer;

  /// Set for a moment after a change.
  bool _isNews = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _announce() {
    _timer?.cancel();
    _timer = Timer(SyncPill.labelTime, () {
      if (mounted) setState(() => _isNews = false);
    });
    setState(() => _isNews = true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncSummaryProvider, (previous, next) {
      if (previous != null && previous.label != next.label) _announce();
    });
    final summary = ref.watch(syncSummaryProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (fill, color) = summary.needsAttention
        ? (colors.errorContainer, colors.onErrorContainer)
        : (colors.surfaceContainerHigh, colors.onSurfaceVariant);
    final duration = AppMotion.of(context, AppMotion.standardDuration);
    // The title comes first where there is little room.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final hasRoom = MediaQuery.sizeOf(context).width / scale >= 350;
    final showLabel =
        hasRoom && (_isNews || summary.isBusy || summary.needsAttention);

    return Semantics(
      button: true,
      label: "Sync: ${summary.label}",
      excludeSemantics: true,
      child: Center(
        widthFactor: 1,
        child: Material(
          color: fill,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
          child: InkWell(
            onTap: () => showSyncSheet(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
              // Not the chosen spacing, which would move the icon off center.
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: AnimatedSwitcher(
                        duration: duration,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(
                              scale: animation,
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                        child: summary.isBusy
                            ? StarLoader.small(
                                key: const ValueKey("busy"),
                                color: colors.primary,
                              )
                            : Icon(
                                summary.icon,
                                key: ValueKey(summary.icon),
                                size: 20,
                                color: summary.needsAttention
                                    ? color
                                    : colors.primary,
                              ),
                      ),
                    ),
                    ClipRect(
                      child: AnimatedAlign(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: showLabel ? 1 : 0,
                        heightFactor: showLabel ? 1 : 0,
                        duration: duration,
                        curve: AppMotion.standard,
                        child: AnimatedOpacity(
                          opacity: showLabel ? 1 : 0,
                          duration: duration,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 6,
                              end: 4,
                            ),
                            child: Text(
                              summary.label,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: color,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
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

/// When Metron was last reached. A sync in this session answers first.
final _lastSyncProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final inSession = ref.watch(
    metronSyncStateProvider.select((state) => state.value?.lastSyncedAt),
  );
  return inSession ??
      ref.watch(driftDatabaseProvider).syncCursorDao.lastCompletedAt();
});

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

    final lastSync = ref.watch(_lastSyncProvider).value;
    final hasRefused = queue.any(_isRefused);
    final outbox = ref.read(driftDatabaseProvider).outboxDao;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SyncHeadline(
            summary: summary,
            lastSync: summary.isBusy ? null : lastSync,
            isCompact: queue.isNotEmpty,
          ),
          if (summary.progress case final progress?) ...[
            const VGap(16),
            WavyProgress(value: progress),
          ],
          if (queue.isNotEmpty) ...[
            const VGap(20),
            SheetRows(
              children: [
                for (final change in queue)
                  SettingsRow(
                    icon: _icon(change),
                    iconColor: _isRefused(change)
                        ? theme.colorScheme.error
                        : null,
                    title: change.name ?? "A comic",
                    subtitle: _describe(change),
                    trailing: _isRefused(change)
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: "Do not send",
                            onPressed: () => outbox.deleteById(change.id),
                          )
                        : null,
                  ),
              ],
            ),
          ],
          const VGap(20),
          FilledButton.icon(
            onPressed: summary.isBusy
                ? null
                : () async {
                    final session = ref.read(sessionCoordinatorProvider);
                    if (hasRefused) await outbox.retryFailedEntries();
                    await session.syncMetronIfNeeded(forceFullSync: true);
                  },
            icon: summary.isBusy
                ? const StarLoader.small()
                : const Icon(Icons.sync),
            label: Text(
              summary.isBusy
                  ? summary.label
                  : hasRefused
                  ? "Try again"
                  : "Sync now",
            ),
          ),
        ],
      ),
    );
  }

  static bool _isRefused(QueuedChange change) =>
      change.state == OutboxState.blocked ||
      change.state == OutboxState.conflict;

  static IconData _icon(QueuedChange change) => switch (change.entityType) {
    OutboxEntityType.collection => Icons.inventory_2_outlined,
    OutboxEntityType.scrobble => Icons.check_circle_outline,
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

/// The state in a shape and a few words: large on its own, or beside the text
/// above a list of changes.
class _SyncHeadline extends StatelessWidget {
  const _SyncHeadline({
    required this.summary,
    required this.lastSync,
    required this.isCompact,
  });

  final SyncSummary summary;
  final DateTime? lastSync;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (fill, color) = summary.needsAttention
        ? (colors.errorContainer, colors.onErrorContainer)
        : (colors.primaryContainer, colors.onPrimaryContainer);
    final size = isCompact ? 64.0 : 128.0;
    final alignment = isCompact ? TextAlign.start : TextAlign.center;
    final isDone = summary.label == "Synced";

    final mark = AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.standardDuration),
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: fill,
        shape: StatusIndicatorIcons.seal,
      ),
      child: Center(
        child: summary.isBusy
            ? StarLoader(size: size * 0.45, color: color)
            : Icon(
                isDone ? Icons.cloud_done_rounded : summary.icon,
                size: size * 0.42,
                color: color,
              ),
      ),
    );
    final text = Column(
      crossAxisAlignment: isCompact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          isDone ? "All caught up" : summary.label,
          textAlign: alignment,
          style:
              (isCompact
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.headlineSmall)
                  ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          summary.detail,
          textAlign: alignment,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (lastSync case final lastSync? when !isCompact) ...[
          const VGap(16),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: SheetRows.color(context),
              shape: const StadiumBorder(),
            ),
            child: SpacedPadding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Icon(Icons.schedule, size: 18, color: colors.primary),
                  Flexible(
                    child: Text(
                      toBeginningOfSentenceCase(
                        DateFormatter.relativeDetailed(lastSync.toLocal()),
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );

    if (isCompact) {
      return Row(
        spacing: 16,
        children: [
          mark,
          Expanded(child: text),
        ],
      );
    }
    return Column(children: [mark, const VGap(16), text]);
  }
}
