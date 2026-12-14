import "package:flex_color_scheme/flex_color_scheme.dart" show Hct;
import "package:material_ui/material_ui.dart";

/// A hue and how strong it is. The lightness comes from each color's role.
typedef AccentTone = ({double hue, double chroma});

/// The colors an accent is made of, and the one recipe that turns them into
/// light, dark and pure black schemes.
///
/// Every accent and the wallpaper colors go through [scheme], so a role such as
/// `primaryContainer` has the same contrast in all of them.
@immutable
class AccentColors {
  const AccentColors({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.neutral,
    this.containerTone = 46,
    this.lightPrimaryTone = 36,
    this.darkPrimaryTone = 80,
  });

  /// The colors Android picked from the wallpaper: its three accents and its
  /// neutral, as ARGB values.
  factory AccentColors.fromWallpaper(List<int> colors) {
    AccentTone tone(int argb) {
      final hct = Hct.fromInt(argb);
      return (hue: hct.hue, chroma: hct.chroma);
    }

    final neutral = tone(colors[3]);
    return AccentColors(
      primary: tone(colors[0]),
      secondary: tone(colors[1]),
      tertiary: tone(colors[2]),
      neutral: (hue: neutral.hue, chroma: neutral.chroma.clamp(0, 10)),
    );
  }

  final AccentTone primary;
  final AccentTone secondary;
  final AccentTone tertiary;

  /// Tints the surfaces, text and outlines.
  final AccentTone neutral;

  /// How light the filled areas are. Yellow and orange turn brown when dark,
  /// so they use a light fill with dark text.
  final int containerTone;
  final int lightPrimaryTone;
  final int darkPrimaryTone;

  static Color _color(AccentTone tone, int lightness) =>
      Color(Hct.from(tone.hue, tone.chroma, lightness.toDouble()).toInt());

  static int _onTone(int fill) => fill >= 60 ? 10 : 98;

  ColorScheme scheme(Brightness brightness, {bool trueBlack = false}) {
    final dark = brightness == Brightness.dark;
    final black = dark && trueBlack;
    const error = (hue: 25.0, chroma: 84.0);
    final outline = (hue: neutral.hue, chroma: neutral.chroma * 1.3);
    final primaryTone = dark ? darkPrimaryTone : lightPrimaryTone;

    Color surface(int light, int dark_, int black_) =>
        _color(neutral, black ? black_ : (dark ? dark_ : light));

    return ColorScheme(
      brightness: brightness,
      primary: _color(primary, primaryTone),
      onPrimary: _color(primary, dark ? 15 : 100),
      primaryContainer: _color(primary, containerTone),
      onPrimaryContainer: _color(primary, _onTone(containerTone)),
      primaryFixed: _color(primary, 90),
      primaryFixedDim: _color(primary, 80),
      onPrimaryFixed: _color(primary, 10),
      onPrimaryFixedVariant: _color(primary, 30),
      secondary: _color(secondary, dark ? 80 : 36),
      onSecondary: _color(secondary, dark ? 15 : 100),
      secondaryContainer: _color(secondary, dark ? 28 : 86),
      onSecondaryContainer: _color(secondary, dark ? 88 : 22),
      secondaryFixed: _color(secondary, 90),
      secondaryFixedDim: _color(secondary, 80),
      onSecondaryFixed: _color(secondary, 10),
      onSecondaryFixedVariant: _color(secondary, 30),
      tertiary: _color(tertiary, dark ? 80 : 36),
      onTertiary: _color(tertiary, dark ? 15 : 100),
      tertiaryContainer: _color(tertiary, 46),
      onTertiaryContainer: _color(tertiary, 98),
      tertiaryFixed: _color(tertiary, 90),
      tertiaryFixedDim: _color(tertiary, 80),
      onTertiaryFixed: _color(tertiary, 10),
      onTertiaryFixedVariant: _color(tertiary, 30),
      error: _color(error, dark ? 80 : 40),
      onError: _color(error, dark ? 15 : 100),
      errorContainer: _color(error, dark ? 30 : 90),
      onErrorContainer: _color(error, dark ? 92 : 20),
      surface: surface(98, 9, 0),
      surfaceDim: surface(88, 6, 0),
      surfaceBright: surface(98, 26, 22),
      surfaceContainerLowest: surface(100, 5, 0),
      surfaceContainerLow: surface(96, 12, 7),
      surfaceContainer: surface(94, 15, 10),
      surfaceContainerHigh: surface(92, 19, 14),
      surfaceContainerHighest: surface(90, 24, 19),
      onSurface: _color(neutral, dark ? 90 : 10),
      onSurfaceVariant: _color(outline, dark ? 80 : 30),
      outline: _color(outline, dark ? 62 : 46),
      outlineVariant: _color(outline, dark ? 30 : 80),
      inverseSurface: _color(neutral, dark ? 90 : 20),
      onInverseSurface: _color(neutral, dark ? 20 : 95),
      inversePrimary: _color(primary, dark ? 40 : 80),
      surfaceTint: _color(primary, primaryTone),
      shadow: Colors.black,
      scrim: Colors.black,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AccentColors &&
      other.primary == primary &&
      other.secondary == secondary &&
      other.tertiary == tertiary &&
      other.neutral == neutral &&
      other.containerTone == containerTone &&
      other.lightPrimaryTone == lightPrimaryTone &&
      other.darkPrimaryTone == darkPrimaryTone;

  @override
  int get hashCode => Object.hash(
    primary,
    secondary,
    tertiary,
    neutral,
    containerTone,
    lightPrimaryTone,
    darkPrimaryTone,
  );
}
