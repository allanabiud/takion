import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/teams/providers/team_details_provider.dart";
import "package:takion/src/presentation/features/issues/paged_issues_screen.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class TeamIssuesScreen extends ConsumerWidget {
  const TeamIssuesScreen({super.key, @pathParam required this.teamId});

  final int teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PagedIssuesScreen(
    owner: IssueListOwner.team,
    id: teamId,
    name: ref.watch(teamDetailsProvider(teamId)).value?.name ?? "",
  );
}
