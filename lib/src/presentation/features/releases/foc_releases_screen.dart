import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class FocReleasesScreen extends ConsumerWidget {
  const FocReleasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedWeekProvider);
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(SortPreferenceContext.releasesFoc),
    );
    final issuesAsync = ref.watch(focReleasesProvider(selectedDate));

    return PagedIssueListScaffold(
      title: "FOC Calendar",
      issuesAsync: issuesAsync,
      transformIssues: (issues) => sortIssues(issues, sortOption),
      header: issuesAsync.maybeWhen(
        data: (issues) => ListHeader(
          count: issues.length,
          unit: "issue",
          sortLabel: contentSortLabel(sortOption),
          onSortTap: () => showSortBottomSheet(
            context,
            ref,
            SortPreferenceContext.releasesFoc,
            contentSortLabel,
          ),
        ),
        orElse: () => null,
      ),
      emptyMessage: "No FOC issues for this week.",
      emptyIcon: Icons.event_note_outlined,
      onRefresh: () async {
        ref.invalidate(focReleasesProvider(selectedDate));
        await ref.read(focReleasesProvider(selectedDate).future);
      },
    );
  }
}
