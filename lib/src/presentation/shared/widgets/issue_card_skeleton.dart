import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";

/// Mirrors an [IssueCard] instead of using one tall placeholder rectangle.
class IssueCardSkeleton extends StatelessWidget {
  const IssueCardSkeleton({super.key, this.width = 120, this.hasName = true});

  final double width;

  /// Whether a name follows the number.
  final bool hasName;

  @override
  Widget build(BuildContext context) {
    final coverHeight = width / (2 / 3);
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: width, height: coverHeight, borderRadius: 14),
          const SizedBox(height: 6),
          SkeletonBox(width: width * .4, height: 14, borderRadius: 4),
          if (hasName) ...[
            const SizedBox(height: 8),
            SkeletonBox(width: width * .8, height: 12, borderRadius: 4),
          ],
        ],
      ),
    );
  }
}
