import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/providers/list_layout_provider.dart";

/// The line above a list: how many there are, how they are sorted, and
/// whether they show as covers or rows.
class ListHeader extends StatelessWidget {
  const ListHeader({
    super.key,
    required this.count,
    required this.unit,
    this.pluralUnit,
    this.sortLabel,
    this.onSortTap,
    this.trailing,
    this.layoutKey,
    this.isSortActive = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.enabled = true,
  });

  final int count;
  final String unit;
  final String? pluralUnit;
  final String? sortLabel;
  final VoidCallback? onSortTap;
  final Widget? trailing;

  /// Adds the button that switches between covers and rows, which every list
  /// that can show both has at the end. See [ListLayoutKeys].
  final String? layoutKey;

  /// Turns the sort button the accent color, as when the list is grouped.
  final bool isSortActive;
  final EdgeInsets padding;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final label = count == 1 ? "1 $unit" : "$count ${pluralUnit ?? "${unit}s"}";
    final sortLabel = this.sortLabel;
    final colors = Theme.of(context).colorScheme;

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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsetsDirectional.only(
                                  start: 12,
                                  end: 14,
                                ),
                                backgroundColor: isSortActive
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerHigh,
                                foregroundColor: isSortActive
                                    ? colors.onPrimaryContainer
                                    : colors.primary,
                              ),
                              onPressed: enabled ? onSortTap : null,
                              icon: const Icon(Icons.swap_vert, size: 20),
                              label: Text(sortLabel!),
                            ),
                          ],
                        ),
                      ),
                ),
              ),
            if (layoutKey case final key?)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: ListLayoutButton(layoutKey: key, enabled: enabled),
              ),
          ],
        ),
      ),
    );
  }
}

/// Switches a list between covers and rows, and remembers it for its page.
class ListLayoutButton extends ConsumerWidget {
  const ListLayoutButton({
    super.key,
    required this.layoutKey,
    this.enabled = true,
  });

  final String layoutKey;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asCovers = ref.watch(listAsCoversProvider(layoutKey));
    final colors = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      tooltip: asCovers ? "Show as a list" : "Show as covers",
      style: IconButton.styleFrom(
        minimumSize: const Size.square(36),
        fixedSize: const Size.square(36),
        padding: EdgeInsets.zero,
        backgroundColor: colors.surfaceContainerHigh,
        foregroundColor: colors.primary,
      ),
      iconSize: 20,
      onPressed: enabled
          ? () => ref.read(listLayoutProvider.notifier).toggle(layoutKey)
          : null,
      icon: Icon(
        asCovers ? Icons.view_agenda_outlined : Icons.grid_view_outlined,
      ),
    );
  }
}
