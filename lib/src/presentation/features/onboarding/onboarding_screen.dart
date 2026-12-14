import "package:auto_route/auto_route.dart";
import "package:file_picker/file_picker.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:takion/src/core/sync/outbox/queue_unsent_library.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/metron_account_service.dart";
import "package:takion/src/core/notifications/notification_service.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/data/common/services/drive_backup_service.dart";
import "package:takion/src/data/common/services/local_backup_service.dart";
import "package:takion/src/presentation/features/onboarding/widgets/all_done_page.dart";
import "package:takion/src/presentation/features/onboarding/widgets/appearance_page.dart";
import "package:takion/src/presentation/features/onboarding/widgets/metron_info_page.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/features/onboarding/widgets/restore_backup_page.dart";
import "package:takion/src/presentation/features/onboarding/widgets/welcome_page.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/features/settings/providers/settings_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";
import "package:takion/src/presentation/shared/shortcut_handler.dart";

@RoutePage()
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _seenOnboardingKey = SettingsKeys.hasSeenOnboarding;

  bool _isCheckingFirstLaunch = true;

  int _currentPage = 0;

  RestoreStatus _restore = RestoreStatus.waiting;

  @override
  void initState() {
    super.initState();
    _checkFirstLaunch();
  }

  Future<void> _checkFirstLaunch() async {
    final settingsDao = ref.read(driftDatabaseProvider).settingsDao;
    final hasSeen = await settingsDao.getBool(_seenOnboardingKey);

    if (!mounted) return;

    if (hasSeen) {
      final metronService = ref.read(metronAccountServiceProvider);
      final hasConnection = await metronService.getConnection();
      if (!mounted) return;

      if (hasConnection) {
        await context.router.replaceAll([const MainRoute()]);
        NotificationService.instance.tryNavigateToMyPulls();
      } else {
        context.router.replace(const AuthorizeMetronRoute());
      }
      return;
    }

    setState(() {
      _isCheckingFirstLaunch = false;
    });
  }

  void _goToPage(int page) {
    setState(() => _currentPage = page);
    if (page == 4) {
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> _finishSetup() async {
    final settingsDao = ref.read(driftDatabaseProvider).settingsDao;
    await settingsDao.setBool(_seenOnboardingKey, true);
    final info = await PackageInfo.fromPlatform();
    await settingsDao.setString(
      SettingsKeys.lastSeenChangelogVersion,
      info.version,
    );
    ShortcutHandler.enableShortcuts();
    if (!mounted || !context.mounted) return;
    await context.router.replaceAll([const MainRoute()]);
    NotificationService.instance.tryNavigateToMyPulls();
  }

  Future<void> _restoreFromDrive() async {
    AppLogger.info("Drive restore started during onboarding");
    setState(() => _restore = RestoreStatus.fromDrive);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final driveService = ref.read(driveSyncServiceProvider);
      if (driveService.currentUser == null) {
        final account = await driveService.signIn();
        if (account == null) {
          if (mounted) {
            setState(() => _restore = RestoreStatus.waiting);
            TakionAlerts.info(
              context,
              "Sign in to Google Drive to restore your backup.",
            );
          }
          return;
        }
      }

      final email = driveService.currentUser!.email;
      bool hadBackup = true;

      try {
        await driveService.restoreFromDrive();
      } on StateError catch (e) {
        if (e.message == "No sync data found on Google Drive") {
          hadBackup = false;
        } else {
          rethrow;
        }
      }

      await ref.read(driveSyncProvider.notifier).enable(email: email);

      if (hadBackup) {
        invalidateCacheBackedProvidersBatched(container.invalidate);
        final isMetronConnected =
            ref.read(metronConnectionProvider).value == true;
        if (isMetronConnected) {
          await queueUnsentLibrary(ref.read(driftDatabaseProvider));
        }
        AppLogger.info("Drive restore completed");
        AppLogger.info("Onboarding completed");
        if (mounted) {
          setState(() => _restore = RestoreStatus.restored);
        }
      } else {
        try {
          ref.read(driveSyncProvider.notifier).setSyncing(true);
          await driveService.triggerSync();
          await ref.read(driveSyncProvider.notifier).updateLastSync();
          AppLogger.info("Initial backup uploaded to Drive");
        } catch (e) {
          AppLogger.warning("Onboarding backup upload failed", error: e);
        } finally {
          ref.read(driveSyncProvider.notifier).setSyncing(false);
        }
        AppLogger.info("Onboarding completed");
        if (mounted) {
          setState(() => _restore = RestoreStatus.nothingFound);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _restore = RestoreStatus.waiting);
        final msg = e.toString().contains("No sync data")
            ? "No backup file found"
            : "Drive restore failed";
        TakionAlerts.safeError(
          context,
          msg == "Drive restore failed" ? e : null,
          userMessage: msg,
        );
      }
    }
  }

  Future<void> _restoreFromLocalFile() async {
    AppLogger.info("Local restore started during onboarding");
    setState(() => _restore = RestoreStatus.fromFile);
    final container = ProviderScope.containerOf(context, listen: false);

    try {
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null) {
        if (mounted) setState(() => _restore = RestoreStatus.waiting);
        return;
      }

      final bytes = await file.readAsBytes();

      final service = ref.read(localBackupServiceProvider);
      await service.importBackupData(bytes);

      invalidateCacheBackedProvidersBatched(container.invalidate);
      await Future<void>.delayed(Duration.zero);

      final isMetronConnected =
          ref.read(metronConnectionProvider).value == true;
      if (isMetronConnected) {
        await queueUnsentLibrary(ref.read(driftDatabaseProvider));
      }

      AppLogger.info("Local restore completed");
      if (mounted) {
        setState(() => _restore = RestoreStatus.restored);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _restore = RestoreStatus.waiting);
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Failed to restore backup",
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingFirstLaunch) {
      return const Scaffold(body: Center(child: StarLoader()));
    }

    final page = switch (_currentPage) {
      0 => WelcomePage(onNext: () => _goToPage(1)),
      1 => AppearancePage(
        onContinue: () => _goToPage(2),
        onBack: () => _goToPage(0),
      ),
      2 => MetronInfoPage(
        onContinue: () => _goToPage(3),
        onBack: () => _goToPage(1),
      ),
      3 => RestoreBackupPage(
        status: _restore,
        onLocalRestore: _restoreFromLocalFile,
        onDriveRestore: _restoreFromDrive,
        onContinue: () => _goToPage(4),
        onBack: () => _goToPage(2),
      ),
      _ => AllDonePage(onFinish: _finishSetup),
    };

    return PopScope(
      canPop: _currentPage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentPage > 0 && !_restore.isRunning) {
          _goToPage(_currentPage - 1);
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.fadeDuration),
                switchInCurve: Curves.easeIn,
                child: KeyedSubtree(key: ValueKey(_currentPage), child: page),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              // Not on the first and the last page, which show covers there.
              child: _FadedOut(
                isHidden: _currentPage == 0 || _currentPage == 4,
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: OnboardingProgressBar(
                        step: (_currentPage - 1).clamp(
                          0,
                          OnboardingProgressBar.count - 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FadedOut extends StatelessWidget {
  const _FadedOut({required this.isHidden, required this.child});

  final bool isHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      excluding: isHidden,
      child: AnimatedOpacity(
        opacity: isHidden ? 0 : 1,
        duration: AppMotion.of(context, AppMotion.fadeDuration),
        child: child,
      ),
    ),
  );
}
