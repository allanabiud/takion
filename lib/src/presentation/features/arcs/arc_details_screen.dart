import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/arcs/providers/arc_details_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/issues_preview_strip.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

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
  bool _isAdding = false;

  Future<void> _addAsReadingList() async {
    setState(() => _isAdding = true);
    try {
      await ref
          .read(localReadingListsProvider.notifier)
          .followArc(widget.arcId);
      if (mounted) {
        TakionAlerts.success(context, "Added to your reading lists");
      }
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Could not add this arc to your reading lists",
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  Widget _buildAction(LocalReadingList? list) {
    final style = detailActionButtonStyle(Theme.of(context));
    if (list != null) {
      return FilledButton.tonalIcon(
        style: style,
        onPressed: () =>
            context.pushRoute(ReadingListDetailsRoute(listId: list.id)),
        icon: const Icon(Icons.playlist_add_check),
        label: const Text("Open reading list"),
      );
    }
    return FilledButton.icon(
      style: style,
      onPressed: _isAdding ? null : _addAsReadingList,
      icon: _isAdding
          ? const SizedBox.square(dimension: 20, child: StarLoader())
          : const Icon(Icons.playlist_add),
      label: const Text("Follow as reading list"),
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
    ref.invalidate(issueListProvider);
    ref.invalidate(issuePreviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(arcDetailsProvider(widget.arcId));
    final localList = ref.watch(
      localReadingListsProvider.select(
        (lists) => lists.value
            ?.where((list) => list.metronArcId == widget.arcId)
            .firstOrNull,
      ),
    );

    return DetailScreenShell<ArcDetails>(
      asyncValue: detailsAsync,
      entityId: widget.arcId,
      entityType: "arc",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "arc-image-${d.id}",
      toTitle: (d) => d.name,
      toActions: (_) => _buildAction(localList),
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      heroWidth: 160,
      heroHeight: 240,
      heroFit: BoxFit.cover,
      sheetContentBuilder: (context, d, ref) =>
          _buildArcSheetSlivers(d, context, ref),
    );
  }

  Iterable<Widget> _buildArcSheetSlivers(
    ArcDetails details,
    BuildContext context,
    WidgetRef ref,
  ) sync* {
    final issuesAsync = ref.watch(
      issuePreviewProvider((owner: IssueListOwner.arc, id: widget.arcId)),
    );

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
          issues: issuesAsync.whenData((page) => page.results),
          count: issuesAsync.value?.count,
          onViewAll: () =>
              context.pushRoute(ArcIssuesRoute(arcId: widget.arcId)),
          onRetry: () => ref.invalidate(
            issuePreviewProvider((owner: IssueListOwner.arc, id: widget.arcId)),
          ),
        ),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        entity: DatabaseEntity.arc,
        metronId: details.id,
        metronUrl: details.resourceUrl,
        comicVineId: details.cvId,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}
