import "dart:math" as math;

import "package:material_ui/material_ui.dart";

/// The app's loading sign: the star from the logo, turning and breathing.
class StarLoader extends StatefulWidget {
  const StarLoader({super.key, this.size = 48, this.color});

  /// Fits inside buttons and list rows.
  const StarLoader.small({super.key, this.size = 20, this.color});

  final double size;
  final Color? color;

  @override
  State<StarLoader> createState() => _StarLoaderState();
}

class _StarLoaderState extends State<StarLoader>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.primary;
    return Semantics(
      label: "Loading",
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            painter: _StarPainter(
              _controller,
              color: color,
              still: MediaQuery.disableAnimationsOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.animation, {required this.color, required this.still})
    : super(repaint: animation);

  final Animation<double> animation;
  final Color color;

  /// Only fades, for people who asked for less movement.
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final wave = math.sin(animation.value * 4 * math.pi);
    final radius = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    if (!still) canvas.rotate(animation.value * 2 * math.pi);

    final inner = radius * (still ? 0.42 : 0.42 + 0.14 * wave);
    final star = Path();
    for (var i = 0; i < 16; i++) {
      // The four main points are longer than the four between them.
      final reach = i.isOdd ? inner : radius * (i % 4 == 0 ? 1 : 0.82);
      final angle = i * math.pi / 8 - math.pi / 2;
      final point = Offset(math.cos(angle), math.sin(angle)) * reach;
      i == 0
          ? star.moveTo(point.dx, point.dy)
          : star.lineTo(point.dx, point.dy);
    }
    star.close();
    canvas.drawPath(
      star,
      Paint()
        ..color = still ? color.withValues(alpha: 0.7 + 0.3 * wave) : color,
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.still != still;
}
