import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/arcs/providers/arc_details_provider.dart";
import "package:takion/src/presentation/features/arcs/providers/arc_issue_list_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/features/issues/issue_card.dart";
import "package:uuid/uuid.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class ArcDetailsScreen extends ConsumerStatefulWidget {
  const ArcDetailsScreen({
    super.key,
    @pathParam required this.arcId,
    this.initialImageUrl,
  });

  final int arcId;
  final String? initialImageUrl;

  @override
  ConsumerState<ArcDetailsScreen> createState() => _ArcDetailsScreenState();
}

class _ArcDetailsScreenState extends ConsumerState<ArcDetailsScreen>
    with ResourceUrlActions<ArcDetails>, DetailRefreshActions<ArcDetails> {
  bool _isLoadingImport = false;

  Future<void> _import() async {
    setState(() => _isLoadingImport = true);
    try {
      final details = await ref.read(arcDetailsProvider(widget.arcId).future);
      final issues = await ref
          .read(catalogRepositoryProvider)
          .getArcIssueListAll(widget.arcId);

      final now = DateTime.now().toUtc();
      final list = LocalReadingList(
        id: const Uuid().v4(),
        title: details.name,
        description: details.desc ?? "",
        isOrdered: true,
        contentType: ListContentType.issue,
        createdAt: now,
        updatedAt: now,
        items: issues.map(localReadingListItemFromIssueList).toList(),
        metronArcId: widget.arcId,
        metronAttributionSource: "Metron Arc",
        metronImageUrl: details.image,
        lastSyncedAt: now,
      );

      await ref.read(localReadingListsProvider.notifier).addList(list);

      if (mounted) {
        TakionAlerts.success(context, "Reading List Imported");
      }
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Failed to import arc as reading list",
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingImport = false);
    }
  }

  Future<void> _removeFromLibrary(LocalReadingList localList) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Remove from Library"),
        content: Text(
          'Are you sure you want to remove "${localList.title}" from your library?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_outline, size: 22),
            label: const Text("Remove"),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(localReadingListsProvider.notifier).deleteList(localList.id);

    if (mounted) {
      TakionAlerts.success(context, "Removed from Library");
    }
  }

  Widget _buildActionRow(LocalReadingList? localList) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: localList != null
          ? FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: theme.textTheme.titleMedium,
                backgroundColor: theme.colorScheme.errorContainer,
                foregroundColor: theme.colorScheme.onErrorContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _removeFromLibrary(localList),
              icon: const Icon(Icons.delete_outline, size: 22),
              label: const Text("Remove from Library"),
            )
          : FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: theme.textTheme.titleMedium,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isLoadingImport ? null : _import,
              icon: _isLoadingImport
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add, size: 22),
              label: const Text("Add to Library"),
            ),
    );
  }

  @override
  String? resourceUrlOf(ArcDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "arc";

  @override
  String shareSubjectOf(ArcDetails details) => details.name;

  @override
  String get entityLabel => "Arc";

  @override
  Future<ArcDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getArcDetails(widget.arcId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(arcDetailsProvider(widget.arcId));
    ref.invalidate(arcIssueListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(arcDetailsProvider(widget.arcId));
    final importedLists =
        ref.watch(localReadingListsProvider).value ??
        const <LocalReadingList>[];
    final localList = importedLists.cast<LocalReadingList?>().firstWhere(
      (l) => l?.metronArcId == widget.arcId,
      orElse: () => null,
    );

    return DetailScreenShell<ArcDetails>(
      asyncValue: detailsAsync,
      entityId: widget.arcId,
      entityType: "arc",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "arc-image-${d.id}",
      toTitle: (d) => d.name,
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      heroWidth: 160,
      heroHeight: 240,
      heroFit: BoxFit.cover,
      initialChildSize: 0.60,
      sheetContentBuilder: (context, d, ref) =>
          _buildArcSheetSlivers(d, context, ref, localList),
    );
  }

  Iterable<Widget> _buildArcSheetSlivers(
    ArcDetails details,
    BuildContext context,
    WidgetRef ref,
    LocalReadingList? localList,
  ) sync* {
    yield SliverToBoxAdapter(child: _buildActionRow(localList));
    final description = details.desc?.trim();
    final hasDescription = description != null && description.isNotEmpty;
    if (hasDescription) {
      yield const SliverToBoxAdapter(child: SizedBox(height: 20));
      yield SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ExpandableDescription(description: description),
        ),
      );
    }
    yield const SliverToBoxAdapter(child: SizedBox(height: 20));
    yield SliverToBoxAdapter(child: _ArcIssuesSection(arcId: details.id));
    yield const SliverToBoxAdapter(child: SizedBox(height: 20));
    yield SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: DatabaseIdsSection(
          metronId: details.id,
          comicVineId: details.cvId,
          gcdId: details.gcdId,
          modifiedAt: details.modified,
        ),
      ),
    );
  }
}

class _ArcIssuesSection extends ConsumerWidget {
  const _ArcIssuesSection({required this.arcId});

  final int arcId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issuesAsync = ref.watch(arcDetailsIssuesProvider(arcId));
    return issuesAsync.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: "Issues"),
            const SizedBox(height: 12),
            SizedBox(
              height: 256,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 4,
                itemBuilder: (context, index) => const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: ShimmerWidget(child: IssueCardSkeleton(width: 140)),
                ),
              ),
            ),
          ],
        ),
      ),
      error: (error, _) => SizedBox(
        height: 220,
        child: AsyncStatePanel.error(
          errorMessage: "Failed to load issues",
          onRetry: () => ref.invalidate(arcDetailsIssuesProvider(arcId)),
        ),
      ),
      data: (page) {
        if (page.results.isEmpty) return const SizedBox.shrink();
        final totalIssueCount = page.count;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title:
                    '$totalIssueCount Issue${totalIssueCount == 1 ? '' : 's'}',
                onViewAll: () =>
                    context.pushRoute(ArcIssuesRoute(arcId: arcId)),
              ),
              const SizedBox(height: 12),
              HorizontalPreviewSection(
                title: "",
                onViewAll: null,
                itemCount: page.results.length,
                height: 256,
                emptyText: "No issues available.",
                itemBuilder: (context, index) {
                  final issue = page.results[index];
                  final issueId = issue.id;
                  return IssueCard(
                    issueId: issueId,
                    imageUrl: issue.image,
                    title:
                        "${issue.series?.name ?? issue.name} #${issue.number}",
                    seriesId: issue.series?.id,
                    seriesName: issue.series?.name,
                    issueNumber: issue.number,
                    compact: true,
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
              ),
            ],
          ),
        );
      },
    );
  }
}
