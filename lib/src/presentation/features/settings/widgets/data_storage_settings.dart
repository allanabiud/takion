import "package:flutter_cache_manager/flutter_cache_manager.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/presentation/features/library/export/collection_csv_export.dart";
import "package:takion/src/presentation/features/settings/providers/settings_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_helpers.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_row.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void showDataStorageSettings(BuildContext context, WidgetRef ref) {
  TakionBottomSheet.show(
    context: context,
    title: "Data & storage",
    child: Consumer(
      builder: (context, ref, _) {
        final appSettings = ref.watch(settingsProvider);
        final cacheSizeAsync = ref.watch(cacheSizeProvider);
        final imageCacheSizeAsync = ref.watch(imageCacheSizeProvider);

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              buildSettingsGroup(context, "Storage", [
                SettingsRow(
                  icon: Icons.storage_outlined,
                  title: "Comic details",
                  trailing: SettingsValue(
                    cacheSizeAsync.when(
                      data: _formatBytes,
                      loading: () => "...",
                      error: (error, _) => "Unknown",
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.image_outlined,
                  title: "Covers",
                  trailing: SettingsValue(
                    imageCacheSizeAsync.when(
                      data: _formatBytes,
                      loading: () => "...",
                      error: (error, _) => "Unknown",
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.sd_card_outlined,
                  title: "Total",
                  trailing: SettingsValue(switch ((
                    cacheSizeAsync.value,
                    imageCacheSizeAsync.value,
                  )) {
                    (final details?, final images?) => _formatBytes(
                      details + images,
                    ),
                    _ => "...",
                  }),
                ),
              ]),
              const SizedBox(height: 24),
              buildSettingsGroup(context, "Free up space", [
                SettingsRow(
                  icon: Icons.hide_image_outlined,
                  isDestructive: true,
                  title: "Clear covers",
                  subtitle: "They are downloaded again when you see them",
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text("Clear image cache?"),
                        content: const Text(
                          "This will remove all cached cover images. They will be re-downloaded when needed.",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text("Cancel"),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text("Clear"),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      PaintingBinding.instance.imageCache.clear();
                      PaintingBinding.instance.imageCache.clearLiveImages();
                      try {
                        await DefaultCacheManager().emptyCache();
                      } catch (e) {
                        AppLogger.warning(
                          "Failed to clear on-disk image cache: $e",
                        );
                      }
                      ref.invalidate(imageCacheSizeProvider);
                      if (context.mounted) {
                        TakionAlerts.success(context, "Image cache cleared");
                      }
                    }
                  },
                ),
                SettingsRow(
                  icon: Icons.delete_sweep_outlined,
                  isDestructive: true,
                  isBusy: appSettings.isBusy,
                  title: "Rebuild cache",
                  subtitle:
                      "Downloads details and covers again. Your library, "
                      "reading lists and unsent changes stay.",
                  onTap: appSettings.isBusy
                      ? null
                      : () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text("Rebuild cache?"),
                              content: const Text(
                                "This clears the network metadata cache and cover images so they re-sync from Metron. "
                                "Your library, reading lists, and offline changes waiting to sync are completely preserved.",
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(false),
                                  child: const Text("Cancel"),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(true),
                                  child: const Text("Rebuild"),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            await ref
                                .read(settingsProvider.notifier)
                                .clearCache();
                            ref.invalidate(cacheSizeProvider);
                            ref.invalidate(imageCacheSizeProvider);
                            if (context.mounted) {
                              TakionAlerts.success(
                                context,
                                "Cache rebuilt - library preserved",
                              );
                            }
                          }
                        },
                ),
              ]),
              const SizedBox(height: 24),
              buildSettingsGroup(context, "Export", [
                SettingsRow(
                  icon: Icons.file_download_outlined,
                  title: "Export collection",
                  subtitle: "Save it as a CSV file",
                  onTap: () => exportCollectionToCsv(ref),
                ),
              ]),
            ],
          ),
        );
      },
    ),
  );
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return "$bytes B";
  if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(1)} KB";
  if (bytes < 1024 * 1024 * 1024) {
    return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
  }
  return "${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB";
}
