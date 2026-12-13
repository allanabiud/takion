import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/features/settings/problem_report.dart";
import "package:takion/src/presentation/features/settings/providers/debug_mode_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/about_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/appearance_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/backup_and_sync_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/collection_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/data_storage_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/device_logs_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/metron_connection_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/notification_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/performance_metrics_settings.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_helpers.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_nav_tile.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

@RoutePage()
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debugEnabled = ref.watch(debugModeProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: ListView(
        padding: context.spaced(const EdgeInsets.symmetric(vertical: 8)),
        children: [
          buildSettingsSectionHeader(context, "Preferences"),
          SettingsNavTile(
            icon: Icons.palette_outlined,
            title: "Appearance",
            isFirst: true,
            subtitle: "Theme, spacing and colors",
            onTap: () => showAppearanceSettings(context),
          ),
          SettingsNavTile(
            icon: Icons.collections_bookmark_outlined,
            title: "Library",
            subtitle: "Defaults and content preferences",
            onTap: () => showCollectionSettings(context, ref),
          ),
          SettingsNavTile(
            icon: Icons.notifications_outlined,
            title: "Notifications",
            isLast: true,
            subtitle: "Weekly pull notifications",
            onTap: () => showNotificationSettings(context, ref),
          ),
          buildSettingsSectionHeader(context, "Account and data"),
          SettingsNavTile(
            icon: LucideIcons.atom,
            title: "Metron",
            isFirst: true,
            subtitle: "Account connection status",
            onTap: () => showMetronConnectionSettings(context, ref),
          ),
          SettingsNavTile(
            icon: Icons.backup_outlined,
            title: "Backup & restore",
            subtitle: "Manage local and cloud backups",
            onTap: () => showBackupAndSyncSettings(context, ref),
          ),
          SettingsNavTile(
            icon: Icons.storage_outlined,
            title: "Data & storage",
            isLast: true,
            subtitle: "Cache and data management",
            onTap: () => showDataStorageSettings(context, ref),
          ),
          if (debugEnabled) ...[
            buildSettingsSectionHeader(context, "Advanced"),
            SettingsNavTile(
              icon: Icons.analytics_outlined,
              title: "Performance metrics",
              isFirst: true,
              subtitle: "System timing and cache stats",
              onTap: () => showPerformanceMetrics(context, ref),
            ),
            SettingsNavTile(
              icon: Icons.bug_report_outlined,
              title: "Device logs",
              isLast: true,
              subtitle: "View and share debug logs",
              onTap: () => showDeviceLogs(context, ref),
            ),
          ],
          buildSettingsSectionHeader(context, "About"),
          SettingsNavTile(
            icon: Icons.info_outline,
            title: "About",
            isFirst: true,
            subtitle: "Takion version and info",
            onTap: () => showAboutSettings(context, ref),
          ),
          SettingsNavTile(
            icon: Icons.flag_outlined,
            title: "Send a report",
            isLast: true,
            subtitle: "Share what went wrong since you opened the app",
            onTap: () => shareProblemReport(context, ref),
          ),
          const VGap(24),
        ],
      ),
    );
  }
}
