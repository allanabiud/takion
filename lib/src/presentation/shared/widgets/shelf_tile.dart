import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";

/// A place to go, shown by what is in it: its name, how many comics there are,
/// and a few of their covers.
class ShelfTile extends StatelessWidget {
  const ShelfTile({
    super.key,
    required this.icon,
    required this.label,
    required this.covers,
    required this.onTap,
    this.count,
    this.places = 3,
    this.corners,
  });

  final IconData icon;
  final String label;

  /// Not shown until it is known.
  final int? count;
  final List<String?> covers;

  /// How many covers fit. Places without one stay empty. Set it to 0 where a
  /// whole row of tiles has none, so that no room is kept for them.
  final int places;
  final BorderRadius? corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      label: count == null ? label : "$label, $count",
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: corners ?? BorderRadius.circular(AppRadius.group),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SpacedPadding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 12,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 32),
                  child: Row(
                    spacing: 8,
                    children: [
                      Icon(icon, size: 22, color: colors.primary),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                      ),
                      if (count case final count?)
                        AnimatedCounterText(
                          value: count,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                if (places > 0)
                  Row(
                    spacing: 4,
                    children: [
                      for (var i = 0; i < places; i++)
                        Expanded(
                          child: i < covers.length
                              ? EntityCover(
                                  key: ValueKey(covers[i]),
                                  imageUrl: covers[i],
                                  borderRadius: AppRadius.smallCover,
                                  cacheWidth: 200,
                                )
                              : AspectRatio(
                                  aspectRatio: 2 / 3,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHigh
                                          .withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.smallCover,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A place to go without covers to show, in the same group as [ShelfTile]s.
class PageLinkTile extends StatelessWidget {
  const PageLinkTile({
    super.key,
    required this.icon,
    required this.label,
    required this.corners,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String label;
  final String? value;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: corners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            spacing: 8,
            children: [
              Icon(icon, size: 22, color: colors.primary),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (value case final value?)
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts tiles in a connected group, with large corners only on the outside.
/// Each inner list is one row. Large text gives every tile its own row.
class TileGroup extends StatelessWidget {
  const TileGroup({super.key, required this.rows});

  final List<List<Widget Function(BorderRadius corners)>> rows;

  @override
  Widget build(BuildContext context) {
    final isLarge = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.4;
    final rows = isLarge
        ? [
            for (final row in this.rows)
              for (final tile in row) [tile],
          ]
        : this.rows;
    Radius radius({required bool isOuter}) =>
        Radius.circular(isOuter ? AppRadius.group : AppRadius.inner);

    return SpacedPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        spacing: 3,
        children: [
          for (final (y, row) in rows.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  for (final (x, tile) in row.indexed)
                    Expanded(
                      child: tile(
                        BorderRadius.only(
                          topLeft: radius(isOuter: y == 0 && x == 0),
                          topRight: radius(
                            isOuter: y == 0 && x == row.length - 1,
                          ),
                          bottomLeft: radius(
                            isOuter: y == rows.length - 1 && x == 0,
                          ),
                          bottomRight: radius(
                            isOuter:
                                y == rows.length - 1 && x == row.length - 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
