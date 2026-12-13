import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class WeeklyReleasesScreen extends ConsumerWidget {
  const WeeklyReleasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = weeklyReleasesProvider(ref.watch(selectedWeekProvider));
    return PagedIssueListScaffold(
      title: "Weekly releases",
      issuesAsync: ref.watch(provider),
      sortContext: SortPreferenceContext.releasesWeekly,
      emptyMessage: "No releases this week.",
      emptyIcon: Icons.new_releases_outlined,
      onRefresh: () => ref.refresh(provider.future),
    );
  }
}
