import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";

/// The layout of every list row with a picture: the picture, the name with the
/// full width, and the lines that belong to it.
class CoverRow extends StatelessWidget {
  const CoverRow({
    super.key,
    required this.isFirst,
    required this.isLast,
    required this.cover,
    required this.title,
    this.subtitle,
    this.children = const [],
    this.trailing,
    this.selected = false,
    this.horizontalMargin = 16,
    this.onTap,
    this.onLongPress,
    this.alignTop = false,
  });

  final bool isFirst;
  final bool isLast;
  final Widget cover;
  final String title;
  final String? subtitle;

  /// Lines below the subtitle.
  final List<Widget> children;
  final Widget? trailing;
  final bool selected;
  final double horizontalMargin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool alignTop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = this.subtitle?.trim();

    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 4 : 0, bottom: isLast ? 12 : 0),
      child: GroupedSurface(
        isFirst: isFirst,
        isLast: isLast,
        selected: selected,
        horizontalMargin: horizontalMargin,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: alignTop
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              cover,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (alignTop) const SizedBox(height: 2),
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: selected ? colors.onPrimaryContainer : null,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: selected
                              ? colors.onPrimaryContainer
                              : colors.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    ...children,
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
