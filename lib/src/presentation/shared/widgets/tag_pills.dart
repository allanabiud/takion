import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:material_ui/material_ui.dart";

/// Short words such as genres, which cannot be tapped.
class TagPills extends StatelessWidget {
  const TagPills({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final label in labels)
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.secondaryContainer,
              shape: const StadiumBorder(),
            ),
            child: SpacedPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSecondaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
