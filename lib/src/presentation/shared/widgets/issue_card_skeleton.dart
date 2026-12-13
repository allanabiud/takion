import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/cover_card.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";

/// Mirrors an [IssueCard] instead of using one tall placeholder rectangle.
class IssueCardSkeleton extends StatelessWidget {
  const IssueCardSkeleton({
    super.key,
    this.width = CoverCard.defaultWidth,
    this.hasName = true,
  });

  final double width;

  /// Whether a name follows the number.
  final bool hasName;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AspectRatio(
            aspectRatio: 2 / 3,
            child: SkeletonBox(borderRadius: AppRadius.coverCard),
          ),
          const VGap(10),
          const SkeletonBox(width: 50, height: 16, borderRadius: 4),
          if (hasName) ...[
            const VGap(10),
            const SkeletonBox(width: 90, height: 12, borderRadius: 4),
          ],
        ],
      ),
    );
  }
}
