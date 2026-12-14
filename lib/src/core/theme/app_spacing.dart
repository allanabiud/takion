import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";

/// How close together the parts of the app are, chosen in Appearance settings.
///
/// Sizes in the code are the comfortable ones. The compact theme makes them
/// smaller with one factor, so things that line up in one line up in both.
@immutable
class AppSpacing extends ThemeExtension<AppSpacing> {
  const AppSpacing._(this._factor);

  static const comfortable = AppSpacing._(1);
  static const compact = AppSpacing._(0.75);

  final double _factor;

  /// For layouts that change shape. Sizes follow from [size] and [cover].
  bool get isCompact => _factor < 1;

  static AppSpacing of(BuildContext context) =>
      Theme.of(context).extension<AppSpacing>() ?? comfortable;

  /// Gaps of 4 or less stay the same, or they would disappear.
  double size(double value) => value <= 4 ? value : value * _factor;

  EdgeInsets insets(EdgeInsets value) => EdgeInsets.fromLTRB(
    size(value.left),
    size(value.top),
    size(value.right),
    size(value.bottom),
  );

  /// A size such as a cover's, which shrinks less than the space around it.
  double cover(double value) => value * (1 + _factor) / 2;

  @override
  AppSpacing copyWith() => this;

  @override
  AppSpacing lerp(AppSpacing? other, double t) => other == null
      ? this
      : AppSpacing._(ui.lerpDouble(_factor, other._factor, t)!);

  @override
  bool operator ==(Object other) =>
      other is AppSpacing && other._factor == _factor;

  @override
  int get hashCode => _factor.hashCode;
}

extension SpacedInsets on BuildContext {
  /// The padding for the chosen spacing. [SpacedPadding] does this on its own.
  EdgeInsets spaced(EdgeInsets padding) => AppSpacing.of(this).insets(padding);
}
