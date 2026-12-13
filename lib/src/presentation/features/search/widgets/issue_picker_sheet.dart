import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

Future<List<IssueList>?> showIssuePickerSheet(
  BuildContext context,
  List<IssueList> issues,
) {
  return showModalBottomSheet<List<IssueList>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (context) {
      final selectedIds = <int>{};
      final filterController = TextEditingController();
      var filterText = "";

      List<IssueList> filteredIssues() {
        if (filterText.isEmpty) return issues;
        final query = filterText.toLowerCase();
        return issues.where((issue) {
          if (issue.name.toLowerCase().contains(query)) return true;
          if (issue.number.toLowerCase().contains(query)) return true;
          final series = issue.series;
          if (series != null && series.name.toLowerCase().contains(query)) {
            return true;
          }
          return false;
        }).toList();
      }

      bool allSelected() => issues
          .where((i) => i.id != null)
          .every((i) => selectedIds.contains(i.id));

      return StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(context);
          final filtered = filteredIssues();
          final selectedCount = selectedIds.length;

          return TakionBottomSheet(
            title: "Select issues",
            titleHeader: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Select issues",
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (issues.length > 1)
                  TextButton(
                    onPressed: () => setSheetState(() {
                      if (allSelected()) {
                        selectedIds.clear();
                      } else {
                        selectedIds.addAll(
                          issues.map((i) => i.id).whereType<int>(),
                        );
                      }
                    }),
                    child: Text(allSelected() ? "Select none" : "Select all"),
                  ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 0,
                    vertical: 4,
                  ),
                  child: TextField(
                    controller: filterController,
                    decoration: const InputDecoration(
                      hintText: "Search issues...",
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (value) {
                      filterText = value;
                      setSheetState(() {});
                    },
                  ),
                ),
                const SizedBox(height: 4),
                if (filtered.isEmpty)
                  SpacedPadding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      'No issues match "$filterText"',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final issue = filtered[index];
                        final issueId = issue.id;
                        final isSelected = selectedIds.contains(issueId);
                        return IssueListTile(
                          key: ValueKey(issueId ?? index),
                          issue: issue,
                          horizontalPadding: 0,
                          allowRemoteHydration: false,
                          isFirst: index == 0,
                          isLast: index == filtered.length - 1,
                          selected: isSelected,
                          trailing: SelectionMark(isSelected: isSelected),
                          onTap: () {
                            if (issueId == null) return;
                            setSheetState(() {
                              if (!selectedIds.remove(issueId)) {
                                selectedIds.add(issueId);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                SpacedPadding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: selectedCount == 0
                          ? null
                          : () {
                              final selected = issues
                                  .where((i) => selectedIds.contains(i.id))
                                  .toList();
                              Navigator.of(context).pop(selected);
                            },
                      child: Text(
                        selectedCount == 0 ? "Add" : "Add $selectedCount",
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
