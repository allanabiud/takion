import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";

/// A row of a timeline: a line down the side with a mark on it, level with the
/// middle of what it belongs to. Rows placed under each other make one line.
class TimelineRail extends StatelessWidget {
  const TimelineRail({
    super.key,
    required this.mark,
    required this.child,
    this.above,
    this.below,
    this.width = 44,
    this.topInset = 0,
    this.bottomInset = 0,
  });

  final Widget mark;

  /// Decides the height.
  final Widget child;

  /// The color of the line to the row before. Null where there is none.
  final Color? above;

  /// The color of the line to the row after. Null where there is none.
  final Color? below;
  final double width;

  /// Empty space in [child] that does not count for the middle.
  final double topInset;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final width = AppSpacing.of(context).cover(this.width);
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: width,
          child: CustomPaint(
            painter: _LinePainter(
              above: above,
              below: below,
              topInset: topInset,
              bottomInset: bottomInset,
            ),
            child: Padding(
              padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
              child: Center(child: mark),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: width),
          child: child,
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.above,
    required this.below,
    required this.topInset,
    required this.bottomInset,
  });

  final Color? above;
  final Color? below;
  final double topInset;
  final double bottomInset;

  static const double _thickness = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final middle = topInset + (size.height - topInset - bottomInset) / 2;
    void line(Color? color, double from, double to) {
      if (color == null) return;
      canvas.drawLine(
        Offset(x, from),
        Offset(x, to),
        Paint()
          ..color = color
          ..strokeWidth = _thickness,
      );
    }

    line(above, 0, middle);
    line(below, middle, size.height);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.above != above ||
      old.below != below ||
      old.topInset != topInset ||
      old.bottomInset != bottomInset;
}
