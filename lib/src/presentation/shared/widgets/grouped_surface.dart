import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";

/// One row of a vertical group: large corners at the ends of the group, small
/// ones between rows, and fully round with the accent color when selected.
class GroupedSurface extends StatelessWidget {
  const GroupedSurface({
    super.key,
    required this.isFirst,
    required this.isLast,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.color,
    this.horizontalMargin = 16,
  });

  final bool isFirst;
  final bool isLast;
  final bool selected;
  final Color? color;
  final double horizontalMargin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  /// The space between two rows.
  static const double gap = 3;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = selected
        ? BorderRadius.circular(AppRadius.card)
        : AppRadius.row(isFirst: isFirst, isLast: isLast);
    final margin = AppSpacing.of(context).size(horizontalMargin);
    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(margin, 0, margin, isLast ? 0 : gap),
        child: Material(
          color: selected
              ? colors.primaryContainer
              : color ?? colors.surfaceContainer,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: selected
                ? IconTheme.merge(
                    data: IconThemeData(color: colors.onPrimaryContainer),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: colors.onPrimaryContainer),
                      child: child,
                    ),
                  )
                : child,
          ),
        ),
      ),
    );
  }
}
