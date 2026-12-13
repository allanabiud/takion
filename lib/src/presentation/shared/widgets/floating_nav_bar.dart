import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// One place in a [FloatingNavBar].
typedef FloatingNavItem = ({
  IconData icon,
  IconData selectedIcon,
  String label,
});

/// The app's tabs, as a pill that floats above the page. The open tab shows its
/// name, which grows out of the icon when it is tapped.
///
/// Use it with [Scaffold.extendBody], and end each page with
/// [bottomSpace] so its last row can scroll clear of the pill.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double _margin = 12;

  /// The space to leave below a page's content, with the pill or without it.
  static double bottomSpace(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + 16;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final page = colors.surface;
    return DecoratedBox(
      // Rows fade out behind the pill instead of being cut off by it.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [page.withValues(alpha: 0), page.withValues(alpha: 0.9)],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: _margin),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, _margin, 16, 0),
          child: Align(
            heightFactor: 1,
            child: Material(
              color: colors.surfaceContainerHighest,
              elevation: 6,
              shadowColor: Colors.black.withValues(alpha: 0.5),
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.all(6),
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
            ),
          ),
        ),
      ),
    );
  }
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
                    padding: EdgeInsets.symmetric(horizontal: 18 + 2 * shown),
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
                            child: Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: Opacity(
                                opacity: shown,
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: color,
                                    fontWeight: FontWeight.w600,
                                  ),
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
