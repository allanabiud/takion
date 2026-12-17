import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/widgets/floating_dock.dart";

/// One place in a [FloatingNavBar].
typedef FloatingNavItem = ({
  IconData icon,
  IconData selectedIcon,
  String label,
});

/// The app's tabs, as a pill that floats above the page. The open tab shows its
/// name, which grows out of the icon when it is tapped.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.beside,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// A [DockButton] at the end of the bar.
  final Widget? beside;

  @override
  Widget build(BuildContext context) => FloatingDock(
    beside: beside,
    // Repaints by itself while a tab grows, not with the page under it.
    child: RepaintBoundary(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              for (final (i, item) in items.indexed)
                _NavItem(
                  item: item,
                  isSelected: i == selectedIndex,
                  onTap: () => onSelected(i),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: isSelected ? 1 : 0),
          duration: AppMotion.of(context, AppMotion.expressiveDuration),
          curve: AppMotion.expressive,
          builder: (context, value, _) {
            // The spring overshoots, which colors cannot follow.
            final shown = value.clamp(0.0, 1.0);
            final color = Color.lerp(
              colors.onSurfaceVariant,
              colors.onPrimary,
              shown,
            );
            return Material(
              color: colors.primary.withValues(alpha: shown),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 52,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16 + 2 * shown),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? item.selectedIcon : item.icon,
                          size: 24,
                          color: color,
                        ),
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: value < 0 ? 0 : value,
                            child: SpacedPadding(
                              padding: context.spaced(
                                const EdgeInsets.only(left: 10),
                              ),
                              // Fades with its color, which needs no layer
                              // of its own as an opacity would.
                              child: Text(
                                item.label,
                                maxLines: 1,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: color?.withValues(
                                    alpha: color.a * shown,
                                  ),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
