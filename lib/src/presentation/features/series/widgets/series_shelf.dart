import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A series as a shelf of comics, with how many are read, waiting to be read
/// and missing. Until [total] and the library's counts are known, it keeps
/// its place with gaps where they will be.
class SeriesShelf extends ConsumerWidget {
  const SeriesShelf({super.key, required this.seriesId, required this.total});

  final int seriesId;

  /// How many issues the series has, or null until it is known.
  final int? total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final progress = ref.watch(
      seriesProgressProvider.select(
        (all) => all.hasValue
            ? all.value![seriesId] ?? (owned: 0, read: 0, unread: 0)
            : null,
      ),
    );
    final total = this.total;
    final isLoading = total == null || progress == null;
    final read = progress?.read ?? 0;
    final unread = progress?.unread ?? 0;
    final library = read + unread;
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
        child: !isLoading && total == 1 && library <= 1
            ? _buildSingle(context, progress)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  FillIn(
                    isLoading: isLoading,
                    placeholder: const ShimmerWidget.gaps(
                      child: SkeletonBox(height: 36, borderRadius: 4),
                    ),
                    child: ComicSpines(
                      total: total ?? 0,
                      read: read,
                      owned: library,
                      height: 36,
                      ownedColor: ownedColor,
                    ),
                  ),
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      _Key(
                        color: colors.primary,
                        count: isLoading ? null : read,
                        label: "Read",
                      ),
                      _Key(
                        color: ownedColor,
                        count: isLoading ? null : unread,
                        label: "To read",
                      ),
                      _Key(
                        color: colors.surfaceContainerHighest,
                        count: isLoading ? null : math.max(0, total - library),
                        label: "Missing",
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  /// A row of one spine says little, so a single comic gets its status.
  Widget _buildSingle(
    BuildContext context,
    ({int owned, int read, int unread})? progress,
  ) {
    final isRead = (progress?.read ?? 0) > 0;
    final isOwned = (progress?.owned ?? 0) > 0;
    return SingleComicStatus(
      isRead: isRead,
      isOwned: isOwned,
      label: switch ((isOwned, isRead)) {
        (true, true) => "Owned and read",
        (true, false) => "Owned, still to read",
        (false, true) => "Read",
        _ => "Not in your library",
      },
      size: 36,
      style: Theme.of(context).textTheme.titleMedium,
    );
  }
}

/// What a color on the shelf means, and how many have it.
class _Key extends StatelessWidget {
  const _Key({required this.color, required this.count, required this.label});

  final Color color;

  /// Null until it is known.
  final int? count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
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
        FillIn(
          isLoading: count == null,
          placeholder: ShimmerWidget.gaps(
            child: SkeletonLine(width: 16, style: style),
          ),
          child: Text("${count ?? 0}", style: style),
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
