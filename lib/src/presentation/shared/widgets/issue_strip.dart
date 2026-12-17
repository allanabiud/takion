import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_card.dart";
import "package:takion/src/presentation/shared/widgets/cover_card.dart";
import "package:takion/src/presentation/shared/widgets/issue_card_skeleton.dart";
import "package:takion/src/presentation/shared/widgets/shimmer_widget.dart";

/// A short sideways list of comics. It is as tall as its cards, so large text
/// always fits.
class IssueStrip extends StatelessWidget {
  const IssueStrip({super.key, required List<IssueList> this.issues});

  const IssueStrip.loading({super.key}) : issues = null;

  static const maxIssues = 10;

  final List<IssueList>? issues;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: context.spaced(const EdgeInsets.symmetric(horizontal: 16)),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CoverCard.gapOf(context),
          children: [
            if (issues case final issues?)
              for (final issue in issues.take(maxIssues))
                IssueCard(
                  key: ValueKey(issue.id ?? issue.name),
                  issueId: issue.id,
                  imageUrl: issue.image,
                  title: issue.displayTitle,
                  seriesId: issue.series?.id,
                  seriesName: issue.series?.name,
                  issueNumber: issue.number,
                  releaseDate: issue.storeDate ?? issue.coverDate,
                  onTap: issue.id == null
                      ? null
                      : () => context.pushRoute(
                          IssueDetailsRoute(
                            issueId: issue.id!,
                            initialImageUrl: issue.image,
                          ),
                        ),
                )
            else
              for (var i = 0; i < 4; i++)
                const ShimmerWidget.gaps(child: IssueCardSkeleton()),
          ],
        ),
      ),
    );
  }
}
