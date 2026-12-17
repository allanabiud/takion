import "package:material_ui/material_ui.dart";

/// A light passing over [child] while it loads.
class ShimmerWidget extends StatefulWidget {
  const ShimmerWidget({super.key, required this.child}) : gapsOnly = false;

  /// Only the [SkeletonBox]es in [child] pulse, softly, and not the surfaces
  /// around them, such as the rows of a list.
  const ShimmerWidget.gaps({super.key, required this.child}) : gapsOnly = true;

  final Widget child;
  final bool gapsOnly;

  @override
  State<ShimmerWidget> createState() => _ShimmerWidgetState();
}

class _ShimmerWidgetState extends State<ShimmerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) {
      return widget.child;
    }
    if (widget.gapsOnly) {
      return ShimmerScope(animation: _controller, child: widget.child);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final t = _controller.value;
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.transparent,
                Colors.white.withValues(alpha: 0.35),
                Colors.transparent,
              ],
              stops: [
                (t - 0.4).clamp(0.0, 1.0),
                t.clamp(0.0, 1.0),
                (t + 0.4).clamp(0.0, 1.0),
              ],
            ).createShader(bounds);
          },
          child: child!,
        );
      },
      child: widget.child,
    );
  }
}

/// Gives the [SkeletonBox]es below a [ShimmerWidget.gaps] its timing, so they
/// pulse together.
class ShimmerScope extends InheritedWidget {
  const ShimmerScope({
    super.key,
    required this.animation,
    required super.child,
  });

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShimmerScope>()?.animation;

  @override
  bool updateShouldNotify(ShimmerScope oldWidget) =>
      animation != oldWidget.animation;
}
