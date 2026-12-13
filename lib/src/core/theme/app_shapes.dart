import "package:flutter/painting.dart";

/// The corner sizes used in the app.
abstract final class AppRadius {
  /// Between the parts of one group.
  static const double inner = 6;
  static const double cover = 14;

  /// Covers small enough for [cover] to look round.
  static const double smallCover = 10;

  /// A cover with its caption.
  static const double coverCard = 18;
  static const double group = 22;
  static const double card = 28;

  /// The corners of a row in a vertical group.
  static BorderRadius row({required bool isFirst, required bool isLast}) =>
      BorderRadius.vertical(
        top: Radius.circular(isFirst ? group : inner),
        bottom: Radius.circular(isLast ? group : inner),
      );
}
