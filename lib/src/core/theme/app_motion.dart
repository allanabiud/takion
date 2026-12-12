import "package:flutter/physics.dart";
import "package:material_ui/material_ui.dart";

/// The app's movement: Material's springs, as curves with a fixed length.
abstract final class AppMotion {
  /// For things that move or change shape when tapped. Overshoots a little.
  static const Curve expressive = _SpringCurve(
    Springs.expressiveDefaultSpatial,
    _expressiveSeconds,
  );
  static const Duration expressiveDuration = Duration(milliseconds: 450);
  static const double _expressiveSeconds = 0.45;

  /// For things seen often, such as lists and progress.
  static const Curve standard = _SpringCurve(
    Springs.standardDefaultSpatial,
    _standardSeconds,
  );
  static const Duration standardDuration = Duration(milliseconds: 300);
  static const double _standardSeconds = 0.3;

  /// For colors and fades, which must not overshoot.
  static const Curve fade = Curves.easeOut;
  static const Duration fadeDuration = Duration(milliseconds: 200);

  /// [duration], or none when the phone asks for less movement.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

class _SpringCurve extends Curve {
  const _SpringCurve(this.spring, this.seconds);

  final SpringDescription spring;
  final double seconds;

  @override
  double transformInternal(double t) =>
      SpringSimulation(spring, 0, 1, 0).x(t * seconds);
}
