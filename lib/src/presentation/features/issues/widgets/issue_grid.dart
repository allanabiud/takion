import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_card.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Comics as covers, for a list that can also show them as rows.
class SliverIssueGrid extends StatelessWidget {
  const SliverIssueGrid({
    super.key,
    required this.issues,
    this.showSeries = true,
    this.isSelected,
    this.onTap,
  });

  final List<IssueList> issues;

  /// Whether the series' name is under each number. Not on a series' page.
  final bool showSeries;

  /// Whether each is picked, while choosing several. Null otherwise.
  final bool Function(IssueList issue)? isSelected;

  /// What a tap does instead of opening the comic.
  final VoidCallback? Function(IssueList issue)? onTap;

  String _titleOf(IssueList issue) {
    if (showSeries) return issue.displayTitle;
    final number = issue.number.trim();
    return number.isEmpty ? issue.name : "#$number";
  }

  @override
  Widget build(BuildContext context) => SliverCoverGrid(
    itemCount: issues.length,
    heightFor: (context, width) => IssueCard.heightFor(
      context,
      titles: showSeries
          ? SliverCoverGrid.longestNames(issues.map(_titleOf))
          : const [],
      width: width,
    ),
    itemBuilder: (context, index, width) {
      final issue = issues[index];
      final id = issue.id;
      final onTap = this.onTap;
      final tap = onTap != null
          ? onTap(issue)
          : id == null
          ? null
          : () => context.pushRoute(
              IssueDetailsRoute(issueId: id, initialImageUrl: issue.image),
            );
      return IssueCard(
        key: ValueKey(id ?? issue.name),
        width: width,
        issueId: id,
        imageUrl: issue.image,
        title: _titleOf(issue),
        seriesId: issue.series?.id,
        seriesName: issue.series?.name,
        issueNumber: issue.number,
        releaseDate: issue.storeDate ?? issue.coverDate,
        selected: isSelected?.call(issue),
        onTap: tap,
        onLongPress: onTap == null ? null : tap,
      );
    },
  );
}
