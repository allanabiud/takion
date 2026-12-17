import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_grid.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/pages/catalog_list_screen.dart";

/// All issues of a character, team or arc.
class PagedIssuesScreen extends StatelessWidget {
  const PagedIssuesScreen({
    super.key,
    required this.owner,
    required this.id,
    required this.name,
  });

  final IssueListOwner owner;
  final int id;
  final String name;

  @override
  Widget build(BuildContext context) => CatalogListScreen<IssueList>(
    title: "Issues",
    subtitle: name,
    unit: "issue",
    sortContext: owner.sortContext,
    sortItems: sortIssues,
    watchPage: (ref, page) =>
        ref.watch(issueListProvider((owner: owner, id: id, page: page))),
    refresh: (ref, page) => ref
        .read(issueListProvider((owner: owner, id: id, page: page)).notifier)
        .refresh(),
    tileBuilder: (issue, {required isFirst, required isLast}) =>
        IssueListTile(issue: issue, isFirst: isFirst, isLast: isLast),
    gridBuilder: (issues) => SliverIssueGrid(issues: issues),
    emptyMessage: "No issues yet",
    emptyIcon: Icons.menu_book_outlined,
  );
}
