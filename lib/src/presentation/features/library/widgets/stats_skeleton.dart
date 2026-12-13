import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class SectionHeaderSkeleton extends StatelessWidget {
  const SectionHeaderSkeleton({super.key, this.showChevron = false});

  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const SkeletonBox(width: 120, height: 20, borderRadius: 4),
        const SizedBox(width: 12),
        Expanded(
          child: Divider(
            height: 1,
            color: theme.colorScheme.primary.withValues(alpha: 0.3),
          ),
        ),
        if (showChevron) ...[
          const SizedBox(width: 8),
          const SkeletonBox(width: 24, height: 24, borderRadius: 4),
        ],
      ],
    );
  }
}
