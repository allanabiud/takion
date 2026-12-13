import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/arcs/providers/arc_details_provider.dart";
import "package:takion/src/presentation/features/issues/paged_issues_screen.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class ArcIssuesScreen extends ConsumerWidget {
  const ArcIssuesScreen({super.key, @pathParam required this.arcId});

  final int arcId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PagedIssuesScreen(
    owner: IssueListOwner.arc,
    id: arcId,
    name: ref.watch(arcDetailsProvider(arcId)).value?.name ?? "",
  );
}
