import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";

/// What part an issue plays in a reading list, such as a tie-in.
class RoleBadge extends StatelessWidget {
  final ItemRole role;

  const RoleBadge({super.key, required this.role});

  static String label(ItemRole role) => switch (role) {
    ItemRole.standard => "Standard",
    ItemRole.prologue => "Prologue",
    ItemRole.core => "Core",
    ItemRole.tieIn => "Tie-in",
    ItemRole.epilogue => "Epilogue",
  };

  /// The color of the list's path beside an item.
  static Color accent(BuildContext context, ItemRole role) {
    final colors = Theme.of(context).colorScheme;
    return switch (role) {
      ItemRole.core || ItemRole.standard => colors.primary,
      ItemRole.tieIn => colors.secondary,
      ItemRole.prologue || ItemRole.epilogue => colors.tertiary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // The main story stands out; the issues around it are quieter.
    final (fill, ink) = switch (role) {
      ItemRole.core => (colors.primary, colors.onPrimary),
      ItemRole.prologue || ItemRole.epilogue => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      ItemRole.tieIn => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      ItemRole.standard => (colors.surfaceContainerHigh, colors.onSurface),
    };

    return Container(
      padding: context.spaced(
        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.inner),
      ),
      child: Text(
        label(role),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: ink,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
