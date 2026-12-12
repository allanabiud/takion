import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_card.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The issues section of a details screen, with its loading and error states.
class IssuesPreviewStrip extends StatelessWidget {
  const IssuesPreviewStrip({
    super.key,
    required this.issues,
    required this.count,
    required this.onViewAll,
    required this.onRetry,
    this.series,
  });

  final AsyncValue<List<IssueList>> issues;

  /// How many issues there are in total.
  final int? count;
  final VoidCallback onViewAll;
  final VoidCallback onRetry;

  /// The series all the issues are from, where the list leaves it out.
  final ({int id, String name})? series;

  static const _title = "Issues";
  static const double _height = 256;

  @override
  Widget build(BuildContext context) {
    final items = issues.value;
    if (items == null) {
      if (issues.hasError) {
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: DetailLayout.margin),
              child: SectionHeader(title: _title),
            ),
            AsyncStatePanel.error(
              errorMessage: "Failed to load issues",
              onRetry: onRetry,
            ),
          ],
        );
      }
      return DetailCardStrip(
        title: _title,
        height: _height,
        spacing: 12,
        itemCount: 4,
        itemBuilder: (_, _) => const ShimmerWidget(child: IssueCardSkeleton()),
      );
    }
    if (items.isEmpty) return const SizedBox.shrink();

    return DetailCardStrip(
      title: _title,
      count: count,
      onViewAll: onViewAll,
      height: _height,
      spacing: 12,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final issue = items[index];
        final issueId = issue.id;
        final name = issue.name.trim();
        final number = issue.number.trim();
        final seriesName = series?.name ?? issue.series?.name;
        return IssueCard(
          issueId: issueId,
          imageUrl: issue.image,
          title: seriesName != null && number.isNotEmpty
              ? "$seriesName #$number"
              : name.isNotEmpty
              ? name
              : seriesName ?? "Issue",
          seriesId: series?.id ?? issue.series?.id,
          seriesName: seriesName,
          releaseDate: issue.storeDate ?? issue.coverDate,
          issueNumber: issue.number,
          onTap: issueId == null
              ? null
              : () => context.pushRoute(
                  IssueDetailsRoute(
                    issueId: issueId,
                    initialImageUrl: issue.image,
                  ),
                ),
        );
      },
    );
  }
}
