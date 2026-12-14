import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/settings_row.dart";

/// The rows of a bottom sheet, each on its own surface in one group. Fill it
/// with [SettingsRow]s.
class SheetRows extends StatelessWidget {
  const SheetRows({super.key, required this.children});

  final List<Widget> children;

  /// The surface of a row in a sheet, where the usual one would not stand out.
  static Color color(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerHigh;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, child) in children.indexed)
        GroupedSurface(
          isFirst: i == 0,
          isLast: i == children.length - 1,
          horizontalMargin: 0,
          color: color(context),
          child: child,
        ),
    ],
  );
}

typedef Choice<T> = ({T value, String label, IconData? icon});

/// A choice between more options than fit in a connected button group. The
/// chosen row turns round and takes the accent color.
class ChoiceRows<T> extends StatelessWidget {
  const ChoiceRows({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
    this.isExclusive = true,
  });

  final List<Choice<T>> choices;
  final Set<T> selected;
  final ValueChanged<T>? onSelected;

  /// Whether only one can be chosen at a time.
  final bool isExclusive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, choice) in choices.indexed)
          _buildRow(
            choice,
            theme,
            isFirst: i == 0,
            isLast: i == choices.length - 1,
            color: selected.contains(choice.value)
                ? colors.onPrimaryContainer
                : onSelected == null
                ? colors.onSurface.withValues(alpha: 0.38)
                : null,
          ),
      ],
    );
  }

  Widget _buildRow(
    Choice<T> choice,
    ThemeData theme, {
    required bool isFirst,
    required bool isLast,
    required Color? color,
  }) {
    final isSelected = selected.contains(choice.value);
    return Semantics(
      inMutuallyExclusiveGroup: isExclusive,
      selected: isExclusive ? isSelected : null,
      checked: isExclusive ? null : isSelected,
      child: GroupedSurface(
        isFirst: isFirst,
        isLast: isLast,
        selected: isSelected,
        horizontalMargin: 0,
        color: theme.colorScheme.surfaceContainerHigh,
        onTap: onSelected == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onSelected!(choice.value);
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: SpacedPadding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              spacing: 14,
              children: [
                if (choice.icon case final icon?)
                  Icon(icon, color: color ?? theme.colorScheme.primary),
                Expanded(
                  child: Text(
                    choice.label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(Icons.check_rounded, color: color)
                else if (!isExclusive)
                  Icon(Icons.add_rounded, color: theme.colorScheme.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
