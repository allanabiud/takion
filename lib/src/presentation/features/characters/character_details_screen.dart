import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/characters/providers/character_details_provider.dart";
import "package:takion/src/presentation/features/characters/providers/character_issue_list_provider.dart";
import "package:takion/src/presentation/features/issues/issues_preview_strip.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

String _monthYear(DateTime date) {
  return "${DateFormatter.monthAbbrev(date)} ${date.year}";
}

@RoutePage()
class CharacterDetailsScreen extends ConsumerStatefulWidget {
  const CharacterDetailsScreen({
    super.key,
    @pathParam required this.characterId,
    this.initialImageUrl,
  });

  final int characterId;
  final String? initialImageUrl;

  @override
  ConsumerState<CharacterDetailsScreen> createState() =>
      _CharacterDetailsScreenState();
}

class _CharacterDetailsScreenState extends ConsumerState<CharacterDetailsScreen>
    with
        ResourceUrlActions<CharacterDetails>,
        FavoriteToggleActions,
        DetailRefreshActions<CharacterDetails> {
  @override
  String? resourceUrlOf(CharacterDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "character";

  @override
  String shareSubjectOf(CharacterDetails details) => details.name;

  @override
  String get entityLabel => "Character";

  @override
  Future<CharacterDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getCharacterDetails(widget.characterId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(characterDetailsProvider(widget.characterId));
    ref.invalidate(characterIssueListProvider);
  }

  Future<void> _toggleFavorite() {
    return toggleFavoriteWithUndo(
      context,
      isFavorite: ref.read(
        isCharacterFavoriteProvider(widget.characterId).future,
      ),
      toggle: () async {
        final repository = ref.read(favoritesRepositoryProvider);
        await repository.toggleCharacterFavorite(widget.characterId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(
      characterDetailsProvider(widget.characterId),
    );
    final isFavoriteAsync = ref.watch(
      isCharacterFavoriteProvider(widget.characterId),
    );
    final isFavorite = isFavoriteAsync.asData?.value ?? false;
    final issueListAsync = ref.watch(
      characterDetailsIssuesProvider(widget.characterId),
    );
    final allIssues = issueListAsync.asData?.value.results ?? [];
    final totalIssueCount = issueListAsync.asData?.value.count ?? 0;
    final isIssuesLoading = issueListAsync.isLoading;

    return DetailScreenShell<CharacterDetails>(
      asyncValue: detailsAsync,
      entityId: widget.characterId,
      loadingImageUrl: widget.initialImageUrl,
      entityType: "character",
      toImageUrl: (d) => d.image,
      toFallbackImageUrl: (d) => null,
      toHeroTag: (d) => "character-image-${d.id}",
      toTitle: (d) => d.name,
      toMeta: (d) => [
        if (d.alias?.trim() case final alias? when alias.isNotEmpty)
          DetailMetaText(alias),
      ],
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      circular: true,
      heroWidth: 220,
      heroHeight: 220,
      toFavorite: (d) => FavoriteToggleButton(
        isFavorite: isFavorite,
        onToggleFavorite: _toggleFavorite,
      ),
      sheetContentBuilder: (context, data, ref) {
        final description = data.desc?.trim();
        final hasDescription = description != null && description.isNotEmpty;
        final hasIssues = allIssues.isNotEmpty;

        DateTime? issueDate(IssueList issue) =>
            issue.storeDate ?? issue.coverDate;

        final dates = allIssues.map(issueDate).where((d) => d != null).toList();
        dates.sort();
        final dateRange = dates.isNotEmpty
            ? "${dates.first!.year} – ${dates.last!.year}"
            : null;

        final distinctSeries = allIssues
            .map((i) => i.series?.name)
            .where((n) => n != null)
            .toSet()
            .length;

        IssueList? firstAppearance;
        if (dates.isNotEmpty) {
          final earliest = dates.first;
          firstAppearance = allIssues.firstWhere(
            (i) => issueDate(i) == earliest,
            orElse: () => allIssues.first,
          );
        }

        final showStats = hasIssues || isIssuesLoading;
        final showFirstAppearance =
            (firstAppearance != null && firstAppearance.id != null) ||
            isIssuesLoading;

        return [
          if (hasDescription)
            DetailSection(
              child: ExpandableDescription(description: description),
            ),
          if (showStats)
            DetailSection(
              child: isIssuesLoading
                  ? const ShimmerWidget(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: SkeletonBox(borderRadius: 12, height: 70),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: SkeletonBox(borderRadius: 12, height: 70),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            flex: 4,
                            child: SkeletonBox(borderRadius: 12, height: 70),
                          ),
                        ],
                      ),
                    )
                  : _CharacterStatsCard(
                      issueCount: totalIssueCount,
                      seriesCount: distinctSeries,
                      dateRange: dateRange,
                    ),
            ),
          if (showFirstAppearance)
            DetailSection(
              child: isIssuesLoading
                  ? const ShimmerWidget(
                      child: SkeletonBox(borderRadius: 14, height: 90),
                    )
                  : _CharacterFirstAppearanceCard(issue: firstAppearance!),
            ),
          if (issueListAsync.value?.results.isNotEmpty ?? true)
            DetailSection(
              fullWidth: true,
              child: IssuesPreviewStrip(
                issues: issueListAsync.whenData(
                  (page) => selectRecentIssues(page.results, targetCount: 10),
                ),
                count: totalIssueCount,
                onViewAll: () => context.pushRoute(
                  CharacterIssuesRoute(characterId: data.id),
                ),
                onRetry: () => ref.invalidate(
                  characterDetailsIssuesProvider(widget.characterId),
                ),
              ),
            ),
          if (data.creators.isNotEmpty)
            DetailSection(
              fullWidth: true,
              child: DetailCardStrip(
                title: "Creators",
                height: 126,
                itemCount: data.creators.length,
                itemBuilder: (context, index) {
                  final creator = data.creators[index];
                  return PersonCard(
                    creatorId: creator.id,
                    name: creator.name.trim().isEmpty
                        ? "Unknown Creator"
                        : creator.name.trim(),
                    width: 95,
                  );
                },
              ),
            ),
          if (data.teams.isNotEmpty)
            DetailSection(
              fullWidth: true,
              child: DetailEntityStrip(
                title: "Teams",
                entityType: "team",
                items: [
                  for (final item in data.teams) (id: item.id, name: item.name),
                ],
                onOpen: (id) => context.pushRoute(TeamDetailsRoute(teamId: id)),
              ),
            ),
          if (data.universes.isNotEmpty)
            DetailSection(
              fullWidth: true,
              child: DetailEntityStrip(
                title: "Universes",
                entityType: "universe",
                items: [
                  for (final item in data.universes)
                    (id: item.id, name: item.name),
                ],
                onOpen: (id) =>
                    context.pushRoute(UniverseDetailsRoute(universeId: id)),
              ),
            ),
          DetailSection(
            child: DatabaseIdsSection(
              metronId: data.id,
              comicVineId: data.cvId,
              gcdId: data.gcdId,
              modifiedAt: data.modified,
            ),
          ),
        ];
      },
    );
  }
}

class _CharacterStatsCard extends StatelessWidget {
  const _CharacterStatsCard({
    required this.issueCount,
    required this.seriesCount,
    required this.dateRange,
  });

  final int issueCount;
  final int seriesCount;
  final String? dateRange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget statCard({required Widget child, int flex = 1}) {
      return Expanded(
        flex: flex,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.5,
            ),
            borderRadius: BorderRadius.circular(AppRadius.cover),
          ),
          child: child,
        ),
      );
    }

    return Row(
      children: [
        statCard(
          flex: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "$issueCount",
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                "Issues",
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        statCard(
          flex: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "$seriesCount",
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                "Series",
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (dateRange != null) ...[
          const SizedBox(width: 6),
          statCard(
            flex: 4,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    dateRange!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    "Date range",
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CharacterFirstAppearanceCard extends StatelessWidget {
  const _CharacterFirstAppearanceCard({required this.issue});

  final IssueList issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seriesName = issue.series?.name.trim();
    final label = seriesName != null && seriesName.isNotEmpty
        ? "$seriesName #${issue.number}"
        : "${issue.name} #${issue.number}";
    final displayDate = issue.storeDate ?? issue.coverDate;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.cover),
      onTap: () => context.pushRoute(
        IssueDetailsRoute(issueId: issue.id!, initialImageUrl: issue.image),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.cover),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.smallCover),
              child: SizedBox(
                width: 60,
                height: 90,
                child: EntityCover(
                  imageUrl: issue.image,
                  width: 60,
                  height: 90,
                  cacheWidth: 120,
                  cacheHeight: 180,
                  borderRadius: 0,
                  aspectRatio: 60 / 90,
                  iconSize: 24,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppRadius.inner),
                    ),
                    child: Text(
                      "FIRST APPEARANCE",
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (displayDate != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      _monthYear(displayDate),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
