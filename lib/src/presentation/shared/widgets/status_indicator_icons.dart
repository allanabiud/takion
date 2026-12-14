import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// The statuses that are on for an issue, always in the same order. Each has a
/// shape of its own, so it can be told apart at a glance. One that changes
/// grows in or shrinks away.
class StatusIndicatorIcons extends StatefulWidget {
  const StatusIndicatorIcons({
    super.key,
    required this.isPulled,
    required this.isCollected,
    required this.isRead,
    required this.isWishlisted,
    this.size = 24,
    this.alignEnd = false,
    this.shrinkToFit = false,
  });

  final bool isPulled;
  final bool isCollected;
  final bool isRead;
  final bool isWishlisted;

  /// The size of each chip. The row keeps this height when it is empty, so
  /// nothing moves when a status changes.
  final double size;

  /// Whether the last chip touches the right edge.
  final bool alignEnd;

  /// Whether chips get smaller, and then overlap, where there is little room.
  /// Use it only where the width is limited.
  final bool shrinkToFit;

  static const double _gap = 4;
  static const double _smallest = 18;

  /// The shape that stands for something that has been read.
  static const ShapeBorder seal = StarBorder(
    points: 8,
    innerRadiusRatio: 0.82,
    pointRounding: 0.6,
    valleyRounding: 0.3,
  );

  List<bool> get _flags => [isPulled, isCollected, isRead, isWishlisted];

  @override
  State<StatusIndicatorIcons> createState() => _StatusIndicatorIconsState();
}

class _StatusIndicatorIconsState extends State<StatusIndicatorIcons>
    with SingleTickerProviderStateMixin {
  // Made on the first change, so a long list does not hold one per row.
  AnimationController? _controller;
  late List<bool> _before = widget._flags;

  static const _icons = [
    (Icons.shopping_bag, "Pulled"),
    (Icons.inventory_2, "In collection"),
    (Icons.check_rounded, "Read"),
    (Icons.turned_in, "Wishlisted"),
  ];

  static const ShapeBorder _pentagon = StarBorder.polygon(
    sides: 5,
    pointRounding: 0.45,
  );

  @override
  void didUpdateWidget(StatusIndicatorIcons old) {
    super.didUpdateWidget(old);
    final changed = [
      for (final (i, flag) in widget._flags.indexed) flag != old._flags[i],
    ].contains(true);
    if (!changed) return;
    _before = old._flags;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: AppMotion.expressiveDuration,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
    } else {
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.size,
      child: widget.shrinkToFit
          ? LayoutBuilder(
              builder: (context, constraints) =>
                  _buildAnimated(context, constraints.maxWidth),
            )
          : _buildAnimated(context, double.infinity),
    );
  }

  Widget _buildAnimated(BuildContext context, double width) {
    final count = widget._flags.where((flag) => flag).length;
    final full = widget.size;
    const gap = StatusIndicatorIcons._gap;
    var size = full;
    var step = full + gap;
    if (count > 0 && count * (full + gap) > width) {
      size = ((width - count * gap) / count).clamp(
        math.min(StatusIndicatorIcons._smallest, full),
        full,
      );
      step = count == 1
          ? size + gap
          : math.min(size + gap, (width - size - gap) / (count - 1));
    }
    Widget row(double t) => _buildRow(context, t, size: size, step: step);
    final controller = _controller;
    return controller == null
        ? row(1)
        : AnimatedBuilder(
            animation: controller,
            builder: (context, _) => row(controller.value),
          );
  }

  Widget _buildRow(
    BuildContext context,
    double t, {
    required double size,
    required double step,
  }) {
    final colors = Theme.of(context).colorScheme;
    final fills = [
      (colors.secondaryContainer, colors.onSecondaryContainer),
      (colors.primaryContainer, colors.onPrimaryContainer),
      (colors.primary, colors.onPrimary),
      (colors.tertiaryContainer, colors.onTertiaryContainer),
    ];
    final shapes = [
      const CircleBorder(),
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(size * 0.28)),
      StatusIndicatorIcons.seal,
      _pentagon,
    ];
    final now = widget._flags;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < now.length; i++)
          if (now[i] || (_before[i] && t < 1))
            _buildChip(
              context,
              size: size,
              step: step,
              icon: _icons[i].$1,
              label: _icons[i].$2,
              fill: fills[i],
              shape: shapes[i],
              amount: now[i] == _before[i]
                  ? 1
                  : now[i]
                  ? AppMotion.expressive.transform(t)
                  : 1 - Curves.easeIn.transform(t),
            ),
      ],
    );
  }

  Widget _buildChip(
    BuildContext context, {
    required double size,
    required double step,
    required IconData icon,
    required String label,
    required (Color, Color) fill,
    required ShapeBorder shape,
    required double amount,
  }) {
    // Each chip takes up [step]. Where that is less than its size, it lies
    // partly over the one before.
    final chip = Semantics(
      label: label,
      child: SizedBox(
        width: step,
        height: size,
        child: OverflowBox(
          minWidth: 0,
          maxWidth: size,
          alignment: widget.alignEnd
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Container(
            width: size,
            height: size,
            decoration: ShapeDecoration(color: fill.$1, shape: shape),
            child: Icon(icon, size: size * 0.58, color: fill.$2),
          ),
        ),
      ),
    );
    if (amount == 1) return chip;
    return Align(
      widthFactor: amount.clamp(0, 1),
      child: Transform.scale(scale: amount.clamp(0, 1.2), child: chip),
    );
  }
}

/// Shows that the user is subscribed to a series, beside the other statuses.
class SubscribedMark extends StatelessWidget {
  const SubscribedMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: colors.secondaryContainer,
        shape: const CircleBorder(),
      ),
      child: Icon(
        Icons.notifications_active,
        size: size * 0.58,
        color: colors.onSecondaryContainer,
        semanticLabel: "Subscribed",
      ),
    );
  }
}
