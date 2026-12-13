import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// A series as comics on a shelf, one spine for each issue: read ones in the
/// accent color, owned ones lighter, and the rest only as an empty place. A
/// series too long to fit is drawn to scale.
class ComicSpines extends StatelessWidget {
  const ComicSpines({
    super.key,
    required this.total,
    required this.read,
    this.owned = 0,
    this.height = 18,
    this.readColor,
    this.ownedColor,
    this.emptyColor,
    this.semanticLabel,
  });

  final int total;
  final int read;

  /// How many are owned, whether read or not.
  final int owned;
  final double height;
  final Color? readColor;
  final Color? ownedColor;
  final Color? emptyColor;

  /// Instead of how many are read and owned.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label:
          semanticLabel ??
          ["$read of $total read", if (owned > 0) "$owned owned"].join(", "),
      excludeSemantics: true,
      child: TweenAnimationBuilder<Offset>(
        // Both amounts move together.
        tween: Tween(end: Offset(read.toDouble(), owned.toDouble())),
        duration: AppMotion.of(context, AppMotion.expressiveDuration),
        curve: Curves.easeOutCubic,
        builder: (context, amounts, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _SpinesPainter(
            total: total,
            read: amounts.dx,
            owned: math.max(amounts.dx, amounts.dy),
            readColor: readColor ?? colors.primary,
            ownedColor:
                ownedColor ??
                Color.lerp(colors.surfaceContainerHigh, colors.primary, 0.42)!,
            emptyColor: emptyColor ?? colors.surfaceContainerHighest,
          ),
        ),
      ),
    );
  }
}

class _SpinesPainter extends CustomPainter {
  const _SpinesPainter({
    required this.total,
    required this.read,
    required this.owned,
    required this.readColor,
    required this.ownedColor,
    required this.emptyColor,
  });

  final int total;
  final double read;
  final double owned;
  final Color readColor;
  final Color ownedColor;
  final Color emptyColor;

  static const double _gap = 2;
  static const double _thinnest = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0 || size.width <= 0) return;
    final room = ((size.width + _gap) / (_thinnest + _gap)).floor();
    final count = math.max(1, math.min(total, room));
    // A short series stays a row of comics, not a row of blocks.
    final width = math.min(
      size.height * 0.75,
      (size.width + _gap) / count - _gap,
    );

    // To scale, one that has started never shows as nothing, and one that is
    // not finished never shows as complete.
    double places(double amount) {
      if (count == total || amount <= 0) return amount;
      if (amount >= total) return count.toDouble();
      return (amount / total * count).clamp(
        math.min(1, amount),
        count - 1.0 < 1 ? 1 : count - 1.0,
      );
    }

    final readPlaces = places(read);
    final ownedPlaces = places(owned);
    final radius = Radius.circular(math.min(width / 2, 3));
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final color = Color.lerp(
        Color.lerp(emptyColor, ownedColor, (ownedPlaces - i).clamp(0, 1)),
        readColor,
        (readPlaces - i).clamp(0, 1),
      )!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (width + _gap), 0, width, size.height),
          radius,
        ),
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_SpinesPainter old) =>
      old.total != total ||
      old.read != read ||
      old.owned != owned ||
      old.readColor != readColor ||
      old.ownedColor != ownedColor ||
      old.emptyColor != emptyColor;
}

/// [ComicSpines] with the amount at the end, as short as it can be.
class SpinesWithCount extends StatelessWidget {
  const SpinesWithCount({
    super.key,
    required this.total,
    required this.read,
    this.owned = 0,
    this.count,
    this.unit,
    this.height = 18,
  });

  final int total;
  final int read;
  final int owned;

  /// The amount to write. The read ones if null.
  final int? count;

  /// What [count] is about, such as "unread", in place of the total.
  final String? unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: ComicSpines(
            total: total,
            read: read,
            owned: owned,
            height: height,
            semanticLabel: unit == null ? null : "${count ?? read} $unit",
          ),
        ),
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: "${count ?? read}",
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
              children: [
                TextSpan(
                  text: unit == null ? "/$total" : " $unit",
                  style: TextStyle(color: color, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            style: theme.textTheme.labelLarge,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
