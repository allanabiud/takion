import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/auth/auth_provider.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/metron_account_service.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/sync/periodic_sync_manager.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/sync/sync_pill.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_helpers.dart";
import "package:takion/src/presentation/providers/rate_limit_status_provider.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

Future<void> disconnectMetronAccount(
  BuildContext context,
  WidgetRef ref,
) async {
  await ref.read(metronAccountServiceProvider).disconnect();
  ref.invalidate(metronConnectionProvider);
  ref.invalidate(authStateProvider);
  if (!context.mounted) return;
  TakionAlerts.info(context, "Disconnected");
}

void showMetronConnectionSettings(BuildContext context, WidgetRef ref) {
  TakionBottomSheet.show(
    context: context,
    title: "Metron",
    child: const MetronConnectionContent(),
  );
}

class MetronConnectionContent extends ConsumerStatefulWidget {
  const MetronConnectionContent({super.key});

  @override
  ConsumerState<MetronConnectionContent> createState() =>
      _MetronConnectionContentState();
}

class _MetronConnectionContentState
    extends ConsumerState<MetronConnectionContent> {
  String? _maskedToken;

  @override
  Widget build(BuildContext context) {
    final metronConnectionAsync = ref.watch(metronConnectionProvider);
    final isConnected = metronConnectionAsync.value == true;
    final theme = Theme.of(context);

    ref.listen(metronConnectionProvider, (previous, next) {
      if (next.value == false) {
        setState(() => _maskedToken = null);
      }
    });

    if (isConnected && _maskedToken == null) {
      Future.microtask(() async {
        final token = await ref
            .read(metronAccountServiceProvider)
            .getStoredToken();
        if (token != null && mounted) {
          setState(() => _maskedToken = maskMetronToken(token));
        }
      });
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  "Account",
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const VGap(8),
              AnimatedSize(
                duration: AppMotion.of(
                  context,
                  const Duration(milliseconds: 400),
                ),
                curve: Curves.easeInOutCubic,
                child: AnimatedSwitcher(
                  duration: AppMotion.of(
                    context,
                    const Duration(milliseconds: 450),
                  ),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.95,
                          end: 1.0,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: buildMetronAccountCard(
                    key: ValueKey("metron_card_$isConnected"),
                    context: context,
                    isConnected: isConnected,
                    maskedToken: _maskedToken ?? "",
                    onConnect: () {
                      Navigator.of(context).pop();
                      context.pushRoute(const AuthorizeMetronRoute());
                    },
                    onDisconnect: () => disconnectMetronAccount(context, ref),
                  ),
                ),
              ),
            ],
          ),
          if (isConnected) ...[
            const VGap(24),
            const _MetronSyncCard(),
            const VGap(24),
            const _ApiUsageCard(),
          ],
        ],
      ),
    );
  }
}

class _MetronSyncCard extends ConsumerStatefulWidget {
  const _MetronSyncCard();

  @override
  ConsumerState<_MetronSyncCard> createState() => _MetronSyncCardState();
}

class _MetronSyncCardState extends ConsumerState<_MetronSyncCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _syncAnimController;
  late final Animation<double> _syncRotation;
  bool _isManualSyncing = false;

  int _syncFrequencyHours = 24;

  @override
  void initState() {
    super.initState();
    _syncAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _syncRotation = Tween<double>(begin: 0, end: -1).animate(
      CurvedAnimation(parent: _syncAnimController, curve: Curves.linear),
    );
    Future.microtask(_loadSyncFrequency);
  }

  Future<void> _loadSyncFrequency() async {
    final db = ref.read(driftDatabaseProvider);
    final hours = await db.settingsDao.getInt(
      SettingsKeys.metronSyncFrequencyHours,
      defaultValue: 24,
    );
    if (mounted) {
      setState(() => _syncFrequencyHours = hours);
    }
  }

  Future<void> _updateSyncFrequency(int hours) async {
    final db = ref.read(driftDatabaseProvider);
    await db.settingsDao.setInt(SettingsKeys.metronSyncFrequencyHours, hours);
    if (mounted) {
      setState(() => _syncFrequencyHours = hours);
    }
    await PeriodicSyncManager.instance.scheduleMetronSync(
      database: db,
      forceReschedule: true,
    );
  }

  @override
  void dispose() {
    _syncAnimController.dispose();
    super.dispose();
  }

  Future<void> _triggerMetronSync() async {
    setState(() => _isManualSyncing = true);
    _syncAnimController.repeat();
    try {
      final syncManager = ref.read(metronSyncManagerProvider);
      final result = await syncManager.syncAll(forceFullSync: true);
      if (!mounted) return;
      if (result.hasError) {
        AppLogger.warning("Manual sync failed", error: result.errorMessage);
        TakionAlerts.error(
          context,
          "Not everything could be synced. Try again in a moment.",
        );
      } else {
        TakionAlerts.success(context, "Metron sync complete");
      }
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(context, e, userMessage: "Metron sync failed");
      }
    } finally {
      if (mounted) {
        _syncAnimController.reset();
        setState(() => _isManualSyncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final syncStateAsync = ref.watch(metronSyncStateProvider);
    final syncManager = ref.watch(metronSyncManagerProvider);
    final syncState = syncStateAsync.value ?? syncManager.currentState;
    final pendingCount =
        ref.watch(pendingOfflineWritesCountProvider).value ?? 0;
    final failedCount = ref.watch(failedOfflineWritesCountProvider).value ?? 0;
    final isSyncing = syncState.isSyncing || _isManualSyncing;

    if (isSyncing && !_syncAnimController.isAnimating) {
      _syncAnimController.repeat();
    } else if (!isSyncing && _syncAnimController.isAnimating) {
      _syncAnimController.reset();
    }

    final rateLimitState = ref.watch(rateLimitStatusProvider);
    final isRateLimited = isSyncing && rateLimitState.burstRemaining <= 0;

    final String subtitle;
    Color? subtitleColor;
    if (isRateLimited) {
      subtitle =
          "Metron allows ${rateLimitState.burstLimit} requests a minute. "
          "Waiting for the next one.";
      subtitleColor = theme.colorScheme.tertiary;
    } else if (isSyncing) {
      subtitle = syncState.currentPhase ?? "Please wait";
    } else if (syncState.hasError) {
      subtitle = syncState.errorMessage ?? "Something went wrong";
      subtitleColor = theme.colorScheme.error;
    } else if (pendingCount > 0) {
      subtitle = pendingCount == 1
          ? "1 change to send"
          : "$pendingCount changes to send";
      subtitleColor = theme.colorScheme.tertiary;
    } else {
      subtitle = "Everything is sent";
    }

    return buildSettingsGroup(context, "Sync", [
      SettingsRow(
        leading: RotationTransition(
          turns: _syncRotation,
          child: Icon(
            isSyncing
                ? Icons.sync
                : syncState.hasError
                ? Icons.sync_problem
                : Icons.cloud_done_outlined,
            color: syncState.hasError
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
        ),
        title: isSyncing
            ? "Syncing"
            : syncState.hasError
            ? "Sync failed"
            : "Synced with Metron",
        subtitleWidget: Text(subtitle, style: TextStyle(color: subtitleColor)),
        below: FilledButton.tonal(
          onPressed: isSyncing ? null : _triggerMetronSync,
          child: const Text("Sync now"),
        ),
      ),
      if (failedCount > 0)
        SettingsRow(
          icon: Icons.error_outline,
          isDestructive: true,
          title: failedCount == 1
              ? "1 change could not be sent"
              : "$failedCount changes could not be sent",
          below: Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => showSyncSheet(context),
                  child: const Text("Details"),
                ),
              ),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: isSyncing
                      ? null
                      : () async {
                          final db = ref.read(driftDatabaseProvider);
                          await db.outboxDao.retryFailedEntries();
                          if (context.mounted) await _triggerMetronSync();
                        },
                  child: const Text("Try again"),
                ),
              ),
            ],
          ),
        ),
      SettingsRow(
        icon: Icons.schedule,
        title: "Sync in the background",
        subtitle: switch (_syncFrequencyHours) {
          0 => "Turned off",
          24 => "Once a day",
          final hours => "Every $hours hours",
        },
        below: ConnectedButtonGroup(
          offColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          buttons: const [
            ConnectedButton(value: 24, label: "Daily"),
            ConnectedButton(value: 12, label: "12 h"),
            ConnectedButton(value: 6, label: "6 h"),
            ConnectedButton(value: 0, label: "Off"),
          ],
          selected: _syncFrequencyHours,
          onSelected: _updateSyncFrequency,
        ),
      ),
    ]);
  }
}

class _ApiUsageCard extends ConsumerWidget {
  const _ApiUsageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(rateLimitStatusProvider);
    final theme = Theme.of(context);
    final used = state.sustainedLimit - state.sustainedRemaining;
    final ratio = used / state.sustainedLimit;
    final progressColor = switch (state.sustainedRemaining /
        state.sustainedLimit) {
      > 0.5 => theme.colorScheme.primary,
      > 0.2 => theme.colorScheme.tertiary,
      _ => theme.colorScheme.error,
    };

    return buildSettingsPanel(context, "API usage", [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${state.sustainedRemaining}",
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: progressColor,
                  ),
                ),
                Text(
                  "of ${state.sustainedLimit} requests remaining",
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: context.spaced(
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            decoration: BoxDecoration(
              color: progressColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.smallCover),
            ),
            child: Text(
              "${state.burstRemaining}/${state.burstLimit}",
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: progressColor,
              ),
            ),
          ),
        ],
      ),
      const VGap(12),
      WavyProgress(value: ratio, color: progressColor),
      if (state.sustainedReset > 0)
        SpacedPadding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Icon(
                Icons.schedule,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                "Reset ${DateFormatter.relativeDetailed(DateTime.fromMillisecondsSinceEpoch(state.sustainedReset * 1000))}",
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
    ]);
  }
}
