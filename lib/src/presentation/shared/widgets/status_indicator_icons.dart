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
    final controller = _controller;
    return SizedBox(
      height: widget.size,
      child: controller == null
          ? _buildRow(context, 1)
          : AnimatedBuilder(
              animation: controller,
              builder: (context, _) => _buildRow(context, controller.value),
            ),
    );
  }

  Widget _buildRow(BuildContext context, double t) {
    final colors = Theme.of(context).colorScheme;
    final fills = [
      (colors.secondaryContainer, colors.onSecondaryContainer),
      (colors.primaryContainer, colors.onPrimaryContainer),
      (colors.primary, colors.onPrimary),
      (colors.tertiaryContainer, colors.onTertiaryContainer),
    ];
    final shapes = [
      const CircleBorder(),
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.size * 0.28),
      ),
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
    required IconData icon,
    required String label,
    required (Color, Color) fill,
    required ShapeBorder shape,
    required double amount,
  }) {
    final size = widget.size;
    final chip = Semantics(
      label: label,
      child: Container(
        width: size,
        height: size,
        margin: widget.alignEnd
            ? const EdgeInsets.only(left: 4)
            : const EdgeInsets.only(right: 4),
        decoration: ShapeDecoration(color: fill.$1, shape: shape),
        child: Icon(icon, size: size * 0.58, color: fill.$2),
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
