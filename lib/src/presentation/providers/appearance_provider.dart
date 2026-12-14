import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/core/theme/accent_colors.dart";
import "package:takion/src/core/theme/app_accent.dart";
import "package:takion/src/core/theme/app_theme.dart";
import "package:takion/src/core/theme/wallpaper_colors.dart";
import "package:takion/src/presentation/providers/theme_provider.dart";

final accentProvider = AsyncNotifierProvider<AccentNotifier, AppAccent>(
  AccentNotifier.new,
);

class AccentNotifier extends AsyncNotifier<AppAccent> {
  @override
  Future<AppAccent> build() async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    return AppAccent.fromStorage(
      await dao.getString(SettingsKeys.accentScheme),
    );
  }

  Future<void> setAccent(AppAccent accent) async {
    state = AsyncData(accent);
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    await dao.setString(SettingsKeys.accentScheme, accent.name);
  }
}

/// The colors of the phone's wallpaper, or null when it does not offer any.
final wallpaperColorsProvider =
    AsyncNotifierProvider<WallpaperColorsNotifier, AccentColors?>(
      WallpaperColorsNotifier.new,
    );

class WallpaperColorsNotifier extends AsyncNotifier<AccentColors?> {
  @override
  Future<AccentColors?> build() => readWallpaperColors();

  /// Picks up a wallpaper changed while the app was in the background.
  Future<void> refresh() async {
    final colors = await readWallpaperColors();
    if (ref.mounted && colors != state.value) state = AsyncData(colors);
  }
}

/// The light and dark themes for the chosen appearance, built only when a
/// choice changes.
final appThemesProvider = Provider<({ThemeData light, ThemeData dark})>((ref) {
  final accent = ref.watch(accentProvider).value ?? AppAccent.green;
  final wallpaper = accent == AppAccent.wallpaper
      ? ref.watch(wallpaperColorsProvider).value
      : null;
  final trueBlack = ref.watch(
    themeProvider.select((settings) => settings.value?.darkIsTrueBlack),
  );
  final isCompact = ref.watch(
    themeProvider.select((settings) => settings.value?.compactSpacing),
  );
  final spacing = isCompact ?? false
      ? AppSpacing.compact
      : AppSpacing.comfortable;
  final colors = wallpaper ?? accent.colors;
  return (
    light: AppThemes.light(colors: colors, spacing: spacing),
    dark: AppThemes.dark(
      colors: colors,
      darkIsTrueBlack: trueBlack ?? false,
      spacing: spacing,
    ),
  );
});
