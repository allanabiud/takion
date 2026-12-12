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
import "package:takion/src/presentation/features/issues/issues_preview_strip.dart";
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

  Widget _buildAction(LocalReadingList? localList) {
    final theme = Theme.of(context);
    final style = detailActionButtonStyle(theme);

    if (localList != null) {
      return FilledButton.icon(
        style: style.copyWith(
          backgroundColor: WidgetStatePropertyAll(
            theme.colorScheme.errorContainer,
          ),
          foregroundColor: WidgetStatePropertyAll(
            theme.colorScheme.onErrorContainer,
          ),
        ),
        onPressed: () => _removeFromLibrary(localList),
        icon: const Icon(Icons.delete_outline),
        label: const Text("Remove from Library"),
      );
    }
    return FilledButton.icon(
      style: style,
      onPressed: _isLoadingImport ? null : _import,
      icon: _isLoadingImport
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.add),
      label: const Text("Add to Library"),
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
    final issuesAsync = ref.watch(arcDetailsIssuesProvider(widget.arcId));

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
          onRetry: () => ref.invalidate(arcDetailsIssuesProvider(widget.arcId)),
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
