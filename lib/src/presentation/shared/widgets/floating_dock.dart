import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";

/// Holds a bar that floats above the page. Use it as the
/// [Scaffold.bottomNavigationBar] together with [Scaffold.extendBody], and end
/// the page with [bottomSpace] so its last row can scroll clear of the bar.
class FloatingDock extends StatelessWidget {
  const FloatingDock({super.key, required this.child, this.shape, this.beside});

  final Widget child;
  final ShapeBorder? shape;

  /// A button that floats at the end of the bar, such as a [DockButton].
  final Widget? beside;

  static const double _margin = 12;

  /// The space to leave below a page's content, with a bar or without one.
  static double bottomSpace(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + 16;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final page = colors.surface;
    return DecoratedBox(
      // Rows fade out behind the bar instead of being cut off by it.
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Flexible(
                  child: Material(
                    color: colors.surfaceContainerHighest,
                    elevation: 6,
                    shadowColor: Colors.black.withValues(alpha: 0.5),
                    shape: shape ?? const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: child,
                    ),
                  ),
                ),
                ?beside,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A button as tall as the bar it floats beside, with the corners of a
/// floating action button.
class DockButton extends StatelessWidget {
  const DockButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  static const double size = 64;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: Material(
          color: colors.primaryContainer,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.coverCard),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: 26, color: colors.onPrimaryContainer),
            ),
          ),
        ),
      ),
    );
  }
}

/// The last sliver of a page whose bar floats in a [FloatingDock].
class SliverDockSpace extends StatelessWidget {
  const SliverDockSpace({super.key});

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(height: FloatingDock.bottomSpace(context)),
  );
}
