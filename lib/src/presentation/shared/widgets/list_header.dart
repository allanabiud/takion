import "package:material_ui/material_ui.dart";

/// The line above a list: how many there are, and how they are sorted.
class ListHeader extends StatelessWidget {
  const ListHeader({
    super.key,
    required this.count,
    required this.unit,
    this.pluralUnit,
    this.sortLabel,
    this.onSortTap,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.enabled = true,
  });

  final int count;
  final String unit;
  final String? pluralUnit;
  final String? sortLabel;
  final VoidCallback? onSortTap;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final label = count == 1 ? "1 $unit" : "$count ${pluralUnit ?? "${unit}s"}";
    final sortLabel = this.sortLabel;

    // The bar has a fixed height, so large text shrinks to fit it.
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (trailing != null)
            Expanded(
              flex: 3,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: trailing,
              ),
            )
          else if (onSortTap != null && sortLabel != null)
            Expanded(
              flex: 3,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.only(left: 12, right: 4),
                    ),
                    onPressed: enabled ? onSortTap : null,
                    icon: const Icon(Icons.swap_vert),
                    label: Text(sortLabel),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
