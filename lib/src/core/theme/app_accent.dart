import "package:flex_color_scheme/flex_color_scheme.dart" show FlexScheme;
import "package:takion/src/core/theme/accent_colors.dart";

/// The accents the user can choose from.
enum AppAccent {
  /// Follows the phone's wallpaper. Needs Android 12. The name is saved.
  wallpaper("Dynamic", null),
  green(
    "Green",
    FlexScheme.green,
    AccentColors(
      primary: (hue: 146, chroma: 53),
      secondary: (hue: 183, chroma: 18),
      tertiary: (hue: 178, chroma: 30),
      neutral: (hue: 146, chroma: 8),
    ),
  ),
  teal(
    "Teal",
    null,
    AccentColors(
      primary: (hue: 190, chroma: 42),
      secondary: (hue: 200, chroma: 16),
      tertiary: (hue: 250, chroma: 34),
      neutral: (hue: 190, chroma: 7),
    ),
  ),
  sky(
    "Sky",
    FlexScheme.aquaBlue,
    AccentColors(
      primary: (hue: 225, chroma: 45),
      secondary: (hue: 205, chroma: 18),
      tertiary: (hue: 187, chroma: 34),
      neutral: (hue: 225, chroma: 7),
    ),
  ),
  blue(
    "Blue",
    FlexScheme.blueM3,
    AccentColors(
      primary: (hue: 257, chroma: 56),
      secondary: (hue: 245, chroma: 20),
      tertiary: (hue: 215, chroma: 36),
      neutral: (hue: 257, chroma: 7),
    ),
  ),
  indigo(
    "Indigo",
    FlexScheme.indigo,
    AccentColors(
      primary: (hue: 279, chroma: 56),
      secondary: (hue: 290, chroma: 22),
      tertiary: (hue: 320, chroma: 36),
      neutral: (hue: 280, chroma: 7),
    ),
  ),
  purple(
    "Purple",
    FlexScheme.deepPurple,
    AccentColors(
      primary: (hue: 307, chroma: 58),
      secondary: (hue: 300, chroma: 22),
      tertiary: (hue: 345, chroma: 38),
      neutral: (hue: 305, chroma: 7),
    ),
  ),
  pink(
    "Pink",
    FlexScheme.sakura,
    AccentColors(
      primary: (hue: 357, chroma: 60),
      secondary: (hue: 10, chroma: 20),
      tertiary: (hue: 40, chroma: 40),
      neutral: (hue: 0, chroma: 7),
    ),
  ),
  red(
    "Red",
    FlexScheme.mandyRed,
    AccentColors(
      primary: (hue: 24, chroma: 70),
      secondary: (hue: 25, chroma: 20),
      tertiary: (hue: 60, chroma: 42),
      neutral: (hue: 22, chroma: 7),
    ),
  ),
  orange(
    "Orange",
    FlexScheme.vesuviusBurn,
    AccentColors(
      primary: (hue: 50, chroma: 66),
      secondary: (hue: 55, chroma: 22),
      tertiary: (hue: 100, chroma: 38),
      neutral: (hue: 50, chroma: 7),
      containerTone: 70,
    ),
  ),
  gold(
    "Gold",
    FlexScheme.gold,
    AccentColors(
      primary: (hue: 84, chroma: 58),
      secondary: (hue: 80, chroma: 24),
      tertiary: (hue: 130, chroma: 34),
      neutral: (hue: 84, chroma: 7),
      containerTone: 78,
    ),
  ),
  mono(
    "Mono",
    FlexScheme.blackWhite,
    AccentColors(
      primary: (hue: 209, chroma: 0),
      secondary: (hue: 209, chroma: 0),
      tertiary: (hue: 209, chroma: 0),
      neutral: (hue: 209, chroma: 0),
      containerTone: 32,
      lightPrimaryTone: 10,
      darkPrimaryTone: 95,
    ),
  );

  const AppAccent(this.label, this._savedAs, [this._colors]);

  final String label;

  /// What earlier versions stored, as a position in [FlexScheme].
  final FlexScheme? _savedAs;
  final AccentColors? _colors;

  /// The accent's colors. [wallpaper] has none of its own, so it falls back to
  /// green where the phone does not offer any.
  AccentColors get colors => _colors ?? green._colors!;

  static AppAccent fromStorage(String? raw) {
    if (raw == null) return green;
    final savedIndex = int.tryParse(raw);
    return values.firstWhere(
      (accent) => savedIndex == null
          ? accent.name == raw
          : accent._savedAs?.index == savedIndex,
      orElse: () => green,
    );
  }
}
