import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/cover_caption.dart";
import "package:takion/src/presentation/shared/widgets/cover_card.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";

/// An [IssueCard] while it loads: the same card, with a blank cover and gaps
/// where its number and name will be.
class IssueCardSkeleton extends StatelessWidget {
  const IssueCardSkeleton({
    super.key,
    this.hasName = true,
    this.width,
    this.compact = false,
  });

  /// Whether a name follows the number.
  final bool hasName;

  /// [CoverCard.widthOf] unless set.
  final double? width;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return CoverCard(
      width: width ?? CoverCard.widthOf(context),
      cover: const AspectRatio(
        aspectRatio: 2 / 3,
        child: SkeletonBox(corners: CoverCard.corners),
      ),
      caption: CoverCaption.skeleton(hasName: hasName, compact: compact),
    );
  }
}
