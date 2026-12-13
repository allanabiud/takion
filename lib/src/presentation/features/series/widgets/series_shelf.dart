import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A series as a shelf of comics, with how many are read, waiting to be read
/// and missing.
class SeriesShelf extends ConsumerWidget {
  const SeriesShelf({super.key, required this.seriesId, required this.total});

  final int seriesId;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final progress = ref.watch(
      seriesProgressProvider.select((all) => all.value?[seriesId]),
    );
    final read = progress?.read ?? 0;
    final owned = progress?.owned ?? 0;
    final ownedColor = Color.lerp(
      colors.surfaceContainerHigh,
      colors.primary,
      0.42,
    )!;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.group),
      ),
      child: SpacedPadding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            ComicSpines(
              total: total,
              read: read,
              owned: owned,
              height: 36,
              ownedColor: ownedColor,
            ),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                _Key(color: colors.primary, count: read, label: "Read"),
                _Key(
                  color: ownedColor,
                  count: math.max(0, owned - read),
                  label: "To read",
                ),
                _Key(
                  color: colors.surfaceContainerHighest,
                  count: math.max(0, total - math.max(owned, read)),
                  label: "Missing",
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What a color on the shelf means, and how many have it.
class _Key extends StatelessWidget {
  const _Key({required this.color, required this.count, required this.label});

  final Color color;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Container(
          width: 7,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Text(
          "$count",
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
