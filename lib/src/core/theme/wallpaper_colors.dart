import "package:flutter/services.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/theme/accent_colors.dart";

const wallpaperColorsChannel = MethodChannel("takion/wallpaper_colors");

/// The colors Android took from the wallpaper, or null before Android 12.
Future<AccentColors?> readWallpaperColors() async {
  try {
    final colors = await wallpaperColorsChannel.invokeListMethod<int>(
      "getColors",
    );
    if (colors == null || colors.length != 4) return null;
    return AccentColors.fromWallpaper(colors);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (e, st) {
    AppLogger.warning("Wallpaper colors failed", error: e, stackTrace: st);
    return null;
  }
}
