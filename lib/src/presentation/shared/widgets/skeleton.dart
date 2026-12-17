import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/shimmer_widget.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// A block standing in for something that is still loading, in its place and
/// at its size.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.corners,
  });

  final double? width, height;
  final double borderRadius;

  /// In place of [borderRadius], for blocks with corners of different sizes,
  /// such as a cover flush with its card.
  final BorderRadius? corners;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    final pulse = ShimmerScope.maybeOf(context);
    Widget box(double alpha) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color.withValues(alpha: alpha),
        borderRadius: corners ?? BorderRadius.circular(borderRadius),
      ),
    );
    if (pulse == null) return box(0.5);
    return AnimatedBuilder(
      animation: pulse,
      // Up and back down once a round, a little stronger at the top.
      builder: (context, _) =>
          box(0.5 + 0.25 * math.sin(pulse.value * math.pi)),
    );
  }
}

/// A line of text that is still loading: exactly as tall as a line in
/// [style], at any text size, so the text takes its place without moving
/// anything.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, required this.width, this.style});

  final double width;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(width),
      child: Stack(
        children: [
          // Sets the height, as text in this style would.
          Text("\u200b", style: style, maxLines: 1),
          Positioned.fill(
            child: FractionallySizedBox(
              heightFactor: 0.7,
              child: SkeletonBox(borderRadius: (style.fontSize ?? 14) / 4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Text that fades into the place a [SkeletonLine] kept for it while [text]
/// was null.
class FillInText extends StatelessWidget {
  const FillInText(
    this.text, {
    super.key,
    required this.placeholderWidth,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  final String? text;
  final double placeholderWidth;
  final TextStyle? style;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    return FillIn(
      isLoading: text == null,
      placeholder: SkeletonLine(width: placeholderWidth, style: style),
      child: text == null
          ? const SizedBox.shrink()
          : Text(text, style: style, maxLines: maxLines, overflow: overflow),
    );
  }
}

/// Shows [placeholder] while [isLoading], then fades [child] in over it, so
/// what arrives lands where its placeholder was.
class FillIn extends StatelessWidget {
  const FillIn({
    super.key,
    required this.isLoading,
    required this.placeholder,
    required this.child,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final bool isLoading;
  final Widget placeholder;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fadeDuration),
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      child: KeyedSubtree(
        key: ValueKey(isLoading),
        child: isLoading ? placeholder : child,
      ),
    );
  }
}
