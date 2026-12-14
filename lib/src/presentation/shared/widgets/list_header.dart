import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";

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
  final EdgeInsets padding;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final label = count == 1 ? "1 $unit" : "$count ${pluralUnit ?? "${unit}s"}";
    final sortLabel = this.sortLabel;

    // The bar has a fixed height, so large text shrinks to fit it.
    return Padding(
      padding: AppSpacing.of(context).insets(padding),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            // Takes all the room that is left, which puts the rest at the end.
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (trailing != null || (onSortTap != null && sortLabel != null))
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.6,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child:
                      trailing ??
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsetsDirectional.only(
                              start: 12,
                              end: 14,
                            ),
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHigh,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                          ),
                          onPressed: enabled ? onSortTap : null,
                          icon: const Icon(Icons.swap_vert, size: 20),
                          label: Text(sortLabel!),
                        ),
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
