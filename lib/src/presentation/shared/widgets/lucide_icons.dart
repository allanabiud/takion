import "package:flutter/widgets.dart";

/// The few [Lucide](https://lucide.dev) icons the app uses.
///
/// The icon package adds about 1.5 MB of fonts that Flutter cannot strip, so
/// `Lucide-subset.ttf` holds only these. To add an icon, rebuild that font
/// from Lucide's full `lucide.ttf` with every code point below, using the
/// fontTools subsetter. Delete its GSUB table first, which the tool rejects.
/// Afterwards set each glyph's left side bearing to its xMin, or the icons
/// shift to the left.
abstract final class LucideIcons {
  static const _family = "Lucide";

  static const scanBarcode = IconData(0xe535, fontFamily: _family);
  static const atom = IconData(0xe3d7, fontFamily: _family);
  static const unlink = IconData(0xe19c, fontFamily: _family);
  static const rotateCcw = IconData(0xe148, fontFamily: _family);
  static const link = IconData(0xe102, fontFamily: _family);
  static const key = IconData(0xe0fd, fontFamily: _family);
  static const badgeCheck = IconData(0xe241, fontFamily: _family);
}
