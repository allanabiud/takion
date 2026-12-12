import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// A progress line with a wave on the finished part.
class WavyProgress extends StatelessWidget {
  const WavyProgress({
    super.key,
    required this.value,
    this.color,
    this.trackColor,
    this.semanticsLabel,
  });

  /// From 0 to 1.
  final double value;
  final Color? color;
  final Color? trackColor;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final target = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return Semantics(
      label: semanticsLabel,
      value: "${(target * 100).round()}%",
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: target),
        duration: AppMotion.of(context, AppMotion.expressiveDuration),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          size: const Size(double.infinity, 12),
          painter: _WavePainter(
            value: value,
            color: color ?? colors.primary,
            track: trackColor ?? colors.outlineVariant,
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.value,
    required this.color,
    required this.track,
  });

  final double value;
  final Color color;
  final Color track;

  static const _stroke = 4.0;
  static const _waveLength = 20.0;
  static const _height = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final start = _stroke / 2;
    final end = size.width - _stroke / 2;
    final tip = start + (end - start) * value;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _stroke;

    final trackStart = value == 0 ? start : tip + _stroke * 2;
    if (trackStart < end) {
      canvas.drawLine(
        Offset(trackStart, middle),
        Offset(end, middle),
        paint..color = track,
      );
    }
    if (value == 0) return;

    // A finished line is straight.
    final height = _height * ((1 - value) * 20).clamp(0, 1);
    final wave = Path()..moveTo(start, middle);
    for (var x = start; x <= tip; x += 1) {
      final angle = (x - start) / _waveLength * 2 * math.pi;
      wave.lineTo(x, middle + math.sin(angle) * height);
    }
    canvas.drawPath(wave, paint..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.value != value || old.color != color || old.track != track;
}
