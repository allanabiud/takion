import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The library split in two, with each side as wide as its share: what has
/// been read, and what is still to be read.
class ReadSplit extends StatelessWidget {
  const ReadSplit({
    super.key,
    required this.read,
    required this.unread,
    required this.corners,
    required this.onRead,
    required this.onUnread,
  });

  final int read;
  final int unread;
  final BorderRadius corners;
  final VoidCallback onRead;
  final VoidCallback onUnread;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = read + unread;
    // Each side keeps enough room for its number and name.
    final share = total == 0 ? 0.5 : (read / total).clamp(0.34, 0.66);
    const inner = Radius.circular(AppRadius.inner);

    return TweenAnimationBuilder<double>(
      tween: Tween(end: share),
      duration: AppMotion.of(context, AppMotion.expressiveDuration),
      curve: AppMotion.expressive,
      builder: (context, share, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 3,
        children: [
          Expanded(
            flex: (share * 1000).round(),
            child: _Side(
              count: read,
              label: "Read",
              color: colors.primary,
              ink: colors.onPrimary,
              corners: corners.copyWith(topRight: inner, bottomRight: inner),
              onTap: onRead,
            ),
          ),
          Expanded(
            flex: ((1 - share) * 1000).round(),
            child: _Side(
              count: unread,
              label: "To read",
              color: colors.primaryContainer,
              ink: colors.onPrimaryContainer,
              corners: corners.copyWith(topLeft: inner, bottomLeft: inner),
              onTap: onUnread,
            ),
          ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({
    required this.count,
    required this.label,
    required this.color,
    required this.ink,
    required this.corners,
    required this.onTap,
  });

  final int count;
  final String label;
  final Color color;
  final Color ink;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: "$label, $count",
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: color,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedCounterText(
                    value: count,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
