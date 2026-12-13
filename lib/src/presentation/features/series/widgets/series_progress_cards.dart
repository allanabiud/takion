import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class SeriesProgressCards extends ConsumerWidget {
  final int seriesId;
  final int total;

  const SeriesProgressCards({
    super.key,
    required this.seriesId,
    required this.total,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownedAsync = ref.watch(seriesOwnedCountProvider(seriesId));
    final readAsync = ref.watch(seriesReadCountProvider(seriesId));

    final owned = ownedAsync.value;
    final read = readAsync.value;
    if (owned == null || read == null) {
      if (ownedAsync.hasError || readAsync.hasError) {
        return const SizedBox.shrink();
      }
      return const ShimmerWidget(
        child: Row(
          children: [
            Expanded(
              child: SkeletonBox(height: 92, borderRadius: AppRadius.group),
            ),
            SizedBox(width: GroupedSurface.gap),
            Expanded(
              child: SkeletonBox(height: 92, borderRadius: AppRadius.group),
            ),
          ],
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: GroupedSurface.gap,
        children: [
          Expanded(
            child: _ProgressTile(
              value: owned,
              total: total,
              label: "Collected",
              icon: Icons.inventory_2_outlined,
              isFirst: true,
            ),
          ),
          Expanded(
            child: _ProgressTile(
              value: read,
              total: total,
              label: "Read",
              icon: Icons.bookmark_added_outlined,
              isFirst: false,
            ),
          ),
        ],
      ),
    );
  }
}

/// One half of a pair: how much of the series is collected or read.
class _ProgressTile extends StatelessWidget {
  const _ProgressTile({
    required this.value,
    required this.total,
    required this.label,
    required this.icon,
    required this.isFirst,
  });

  final int value;
  final int total;
  final String label;
  final IconData icon;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.horizontal(
          left: isFirst ? outer : inner,
          right: isFirst ? inner : outer,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(icon, size: 20, color: colors.primary),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                text: "$value",
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: " of $total",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            WavyProgress(
              value: total > 0 ? value / total : 0,
              semanticsLabel: label,
            ),
          ],
        ),
      ),
    );
  }
}
