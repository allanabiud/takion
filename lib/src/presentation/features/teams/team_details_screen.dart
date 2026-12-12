import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/teams/providers/team_details_provider.dart";
import "package:takion/src/presentation/features/teams/providers/team_issue_list_provider.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/features/issues/issues_preview_strip.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class TeamDetailsScreen extends ConsumerStatefulWidget {
  const TeamDetailsScreen({
    super.key,
    @pathParam required this.teamId,
    this.initialImageUrl,
  });

  final int teamId;
  final String? initialImageUrl;

  @override
  ConsumerState<TeamDetailsScreen> createState() => _TeamDetailsScreenState();
}

class _TeamDetailsScreenState extends ConsumerState<TeamDetailsScreen>
    with ResourceUrlActions<TeamDetails>, DetailRefreshActions<TeamDetails> {
  @override
  String? resourceUrlOf(TeamDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "team";

  @override
  String shareSubjectOf(TeamDetails details) => details.name;

  @override
  String get entityLabel => "Team";

  @override
  Future<TeamDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getTeamDetails(widget.teamId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(teamDetailsProvider(widget.teamId));
    ref.invalidate(teamIssueListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(teamDetailsProvider(widget.teamId));

    return DetailScreenShell<TeamDetails>(
      asyncValue: detailsAsync,
      entityId: widget.teamId,
      entityType: "team",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "team-image-${d.id}",
      toTitle: (d) => d.name,
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      heroWidth: 160,
      heroHeight: 240,
      heroFit: BoxFit.cover,
      sheetContentBuilder: (context, d, ref) =>
          _buildTeamSheetSlivers(d, context, ref),
    );
  }

  Iterable<Widget> _buildTeamSheetSlivers(
    TeamDetails details,
    BuildContext context,
    WidgetRef ref,
  ) sync* {
    final issuesAsync = ref.watch(teamDetailsIssuesProvider(widget.teamId));

    if (details.desc?.trim() case final description?
        when description.isNotEmpty) {
      yield DetailSection(
        child: ExpandableDescription(description: description),
      );
    }
    if (issuesAsync.value?.results.isNotEmpty ?? true) {
      yield DetailSection(
        fullWidth: true,
        child: IssuesPreviewStrip(
          issues: issuesAsync.whenData(
            (page) =>
                selectRecentDistinctSeriesIssues(page.results, targetCount: 10),
          ),
          count: issuesAsync.value?.count,
          onViewAll: () =>
              context.pushRoute(TeamIssuesRoute(teamId: widget.teamId)),
          onRetry: () =>
              ref.invalidate(teamDetailsIssuesProvider(widget.teamId)),
        ),
      );
    }
    if (details.creators.isNotEmpty) {
      yield DetailSection(
        fullWidth: true,
        child: DetailCardStrip(
          title: "Creators",
          height: 126,
          itemCount: details.creators.length,
          itemBuilder: (context, index) {
            final creator = details.creators[index];
            return PersonCard(
              creatorId: creator.id,
              name: creator.name.trim().isEmpty
                  ? "Unknown Creator"
                  : creator.name.trim(),
              width: 95,
            );
          },
        ),
      );
    }
    if (details.universes.isNotEmpty) {
      yield DetailSection(
        fullWidth: true,
        child: DetailEntityStrip(
          title: "Universes",
          entityType: "universe",
          items: [
            for (final item in details.universes)
              (id: item.id, name: item.name),
          ],
          onOpen: (id) =>
              context.pushRoute(UniverseDetailsRoute(universeId: id)),
        ),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        metronId: details.id,
        comicVineId: details.cvId,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}
