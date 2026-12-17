import "dart:math" as math;

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/sharing/reading_list_sharing_service.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/add_local_reading_list_items_bottom_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/local_reading_list_details_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_cover.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_wall.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_grid_item.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_timeline_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:url_launcher/url_launcher.dart";

@RoutePage()
class ReadingListDetailsScreen extends ConsumerStatefulWidget {
  final String? listId;
  final int? id;

  const ReadingListDetailsScreen({
    super.key,
    @PathParam("listId") this.listId,
    @PathParam("id") this.id,
  });

  @override
  ConsumerState<ReadingListDetailsScreen> createState() =>
      _ReadingListDetailsScreenState();
}

enum _ReadingListMenuAction { edit, copy, share, browser, refresh, delete }

class _ReadingListDetailsScreenState
    extends ConsumerState<ReadingListDetailsScreen>
    with FavoriteToggleActions, ResourceUrlActions<MetronReadingListDetail> {
  bool _isLoadingFollow = false;
  bool _isAddingMissingToWishlist = false;
  bool _wasChecked = false;

  int? get _resolvedMetronId {
    if (widget.id != null) return widget.id;
    if (widget.listId != null) {
      if (widget.listId!.startsWith("metron-")) {
        return int.tryParse(widget.listId!.replaceFirst("metron-", ""));
      }
      return int.tryParse(widget.listId!);
    }
    return null;
  }

  @override
  String? resourceUrlOf(MetronReadingListDetail details) {
    final resourceUrl = details.resourceUrl?.trim();
    if (resourceUrl != null && resourceUrl.isNotEmpty) return resourceUrl;
    return details.attributionUrl?.trim();
  }

  @override
  String get resourceLabel => "reading list";

  @override
  String shareSubjectOf(MetronReadingListDetail details) => details.name;

  void _openItemDetails(LocalReadingListItem item) {
    final idString = item.targetId.replaceAll(RegExp(r"^.*-"), "");
    final id = int.tryParse(idString);
    if (id == null || id <= 0) return;

    if (item.isSeries) {
      context.pushRoute(SeriesDetailsRoute(seriesId: id));
      return;
    }
    context.pushRoute(IssueDetailsRoute(issueId: id));
  }

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    LocalReadingList list,
  ) {
    final repository = ref.read(favoritesRepositoryProvider);
    return toggleFavoriteWithUndo(
      context,
      isFavorite: repository.isReadingListFavorite(list.id),
      toggle: () => repository.toggleReadingListFavorite(list.id),
    );
  }

  LocalReadingListsNotifier get _lists =>
      ref.read(localReadingListsProvider.notifier);

  Future<void> _followMetronList(MetronReadingListDetailData data) async {
    setState(() => _isLoadingFollow = true);
    try {
      await _lists.followMetronList(data);
      if (mounted) {
        TakionAlerts.success(context, "Added to your reading lists");
      }
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Failed to follow reading list",
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingFollow = false);
    }
  }

  Future<void> _copy(LocalReadingList list) async {
    try {
      final copy = await _lists.copyList(list);
      if (!mounted) return;
      TakionAlerts.success(context, "Copied to a list of your own");
      context.replaceRoute(ReadingListDetailsRoute(listId: copy.id));
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not copy the reading list",
      );
    }
  }

  Future<void> _share(LocalReadingList list) async {
    try {
      await ref.read(readingListSharingServiceProvider).shareReadingList(list);
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not share the reading list",
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    LocalReadingList list,
  ) async {
    final isMetron = list.isMetronImported;
    final titleText = isMetron ? "Remove from library" : "Delete reading list";
    final contentText = isMetron
        ? 'Are you sure you want to remove "${list.title}" from your library?'
        : 'Are you sure you want to delete "${list.title}"?';
    final actionText = isMetron ? "Remove" : "Delete";
    final successText = isMetron
        ? "Removed from library"
        : "Reading list deleted";

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titleText),
        content: Text(contentText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline, size: 22),
            label: Text(actionText),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await _lists.deleteList(list.id);
      if (!context.mounted) return;
      TakionAlerts.success(context, successText);
      context.router.pop();
    } catch (e) {
      if (!context.mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not remove the reading list",
      );
    }
  }

  Future<void> _addMissingIssuesToWishlist(
    List<LocalReadingListItem> items,
  ) async {
    setState(() => _isAddingMissingToWishlist = true);
    try {
      final statuses = await ref.read(collectionIssueStatusMapProvider.future);
      if (!mounted) return;
      final missing = [
        for (final item in items)
          if (!item.isSeries && item.metronId > 0)
            if (statuses[item.metronId] case final status
                when status == null ||
                    !(status.isCollected ||
                        status.isRead ||
                        status.isWishlisted))
              item,
      ];
      if (missing.isEmpty) {
        TakionAlerts.info(context, "Nothing is missing from this list");
        return;
      }
      final wishlist = ref.read(localWishlistRepositoryProvider);
      await editIssuesWithUndo(
        context: context,
        container: ProviderScope.containerOf(context, listen: false),
        issueIds: [for (final item in missing) item.metronId],
        edit: () async {
          for (final item in missing) {
            await wishlist.addToWishList(
              issueId: item.metronId,
              seriesId: item.seriesId,
              seriesName: item.hasName ? item.seriesName : null,
              issueNumber: item.issueNumber,
            );
          }
          return missing.length;
        },
        message: (count) => count == 1
            ? "1 comic added to your wishlist"
            : "$count comics added to your wishlist",
      );
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Failed to add missing issues to wishlist",
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingMissingToWishlist = false);
    }
  }

  Future<void> _refresh(LocalReadingList list, {required bool isStored}) async {
    try {
      var hasChanges = true;
      if (isStored) {
        hasChanges = await _lists.refreshFollowed(list);
      } else if (list.metronSourceId case final id?) {
        await ref
            .read(catalogRepositoryProvider)
            .getReadingListDetail(id, forceRefresh: true);
        ref.invalidate(metronReadingListDetailProvider(id));
        await ref.read(metronReadingListDetailProvider(id).future);
      }
      if (!mounted) return;
      TakionAlerts.success(
        context,
        hasChanges ? "Reading list updated" : "Already up to date",
      );
    } catch (e) {
      if (mounted) {
        TakionAlerts.safeError(
          context,
          e,
          userMessage: "Failed to refresh reading list",
        );
      }
    }
  }

  /// Null for a Metron list that is not in the library, which has no favorite.
  Widget? _buildFavorite(LocalReadingList? localList) {
    if (localList == null) return null;
    return FavoriteToggleButton(
      isFavorite:
          ref.watch(isReadingListFavoriteProvider(localList.id)).value ?? false,
      onToggleFavorite: () => _toggleFavorite(context, ref, localList),
    );
  }

  Widget _buildActionRow({
    required LocalReadingList list,
    LocalReadingList? localList,
    MetronReadingListDetailData? metronData,
  }) {
    final style = detailActionButtonStyle(Theme.of(context));
    const spinner = SizedBox.square(dimension: 20, child: StarLoader());

    if (localList == null && metronData != null) {
      return DetailActionRow(
        primary: FilledButton.icon(
          style: style,
          onPressed: _isLoadingFollow
              ? null
              : () => _followMetronList(metronData),
          icon: _isLoadingFollow
              ? spinner
              : const Icon(Icons.bookmark_add_outlined),
          label: const Text("Follow list"),
        ),
        secondary: [
          DetailIconAction(
            icon: Icons.playlist_add_check,
            tooltip: "Add missing issues to wishlist",
            onPressed: _isAddingMissingToWishlist
                ? null
                : () => _addMissingIssuesToWishlist(list.items),
          ),
        ],
      );
    }

    return DetailActionRow(
      primary: list.isMetronImported
          ? FilledButton.tonalIcon(
              style: style,
              onPressed: _isAddingMissingToWishlist
                  ? null
                  : () => _addMissingIssuesToWishlist(list.items),
              icon: _isAddingMissingToWishlist
                  ? spinner
                  : const Icon(Icons.playlist_add_check),
              label: const Text("Wishlist missing"),
            )
          : FilledButton.icon(
              style: style,
              onPressed: () =>
                  AddLocalReadingListItemsBottomSheet.show(context, list),
              icon: const Icon(Icons.add),
              label: const Text("Add items"),
            ),
      secondary: [
        DetailIconAction(
          icon: Icons.share,
          tooltip: "Share as a file",
          onPressed: () => _share(list),
        ),
      ],
    );
  }

  Widget _buildUpNext(List<LocalReadingListItem> items) {
    final nextItem = items
        .where((item) => !ref.watch(readingListItemIsReadProvider(item)))
        .firstOrNull;
    if (nextItem == null) return const SizedBox.shrink();

    final issueId = nextItem.isSeries ? 0 : nextItem.metronId;
    return SpacedPadding(
      padding: const EdgeInsets.fromLTRB(
        DetailLayout.margin,
        DetailLayout.sectionGap,
        DetailLayout.margin,
        0,
      ),
      child: TitledSection(
        title: "Up next",
        child: ReadingListItemRow(
          item: nextItem,
          isFirst: true,
          isLast: true,
          trailing: issueId <= 0
              ? null
              : IconButton.filledTonal(
                  tooltip: "Mark read",
                  onPressed: () => showScrobbleSheet(
                    context: context,
                    ref: ref,
                    issueId: issueId,
                  ),
                  icon: const Icon(Icons.check),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader(LocalReadingList list, MetronReadingListDetail? detail) {
    final theme = Theme.of(context);
    final String? firstCoverUrl = list.metronImageUrl ?? detail?.image;
    final covers = {
      if (firstCoverUrl != null && firstCoverUrl.isNotEmpty) firstCoverUrl,
      ...readingListWallCovers(ref, list, count: 24),
    }.toList();

    final screenHeight = MediaQuery.sizeOf(context).height;
    final sheetTop = screenHeight * (1.0 - DetailLayout.sheetSize);
    final headerBackdropHeight = math.max(350.0, sheetTop + 48);

    return SizedBox(
      height: headerBackdropHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (covers.isNotEmpty)
            ReadingListWall(
              covers: covers,
              tileWidth: AppSpacing.of(context).cover(64),
            )
          else
            Container(color: theme.colorScheme.surfaceContainerHighest),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  theme.colorScheme.surface.withValues(alpha: 0.75),
                  Colors.transparent,
                  theme.colorScheme.surface.withValues(alpha: 0.75),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: Center(
                child: BackButton(style: detailHeaderIconButtonStyle(theme)),
              ),
              actions: [
                SpacedPadding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: PopupMenuButton<_ReadingListMenuAction>(
                      tooltip: "More options",
                      style: detailHeaderIconButtonStyle(theme),
                      onSelected: (action) async {
                        switch (action) {
                          case _ReadingListMenuAction.edit:
                            context.pushRoute(
                              LocalReadingListEditRoute(listId: list.id),
                            );
                          case _ReadingListMenuAction.share:
                            if (detail != null) {
                              shareResourceUrl(context, detail);
                            } else {
                              await _share(list);
                            }
                          case _ReadingListMenuAction.copy:
                            await _copy(list);
                          case _ReadingListMenuAction.browser:
                            final url =
                                detail?.attributionUrl ??
                                list.metronAttributionUrl;
                            if (url != null) {
                              final uri = Uri.tryParse(url);
                              if (uri != null) await launchUrl(uri);
                            }
                          case _ReadingListMenuAction.refresh:
                            await _refresh(list, isStored: detail == null);
                          case _ReadingListMenuAction.delete:
                            _confirmDelete(context, list);
                        }
                      },
                      itemBuilder: (context) => [
                        if (!list.isMetronImported && detail == null)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.edit,
                            child: Text("Edit"),
                          )
                        else if (detail == null)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.copy,
                            child: Text("Copy to edit"),
                          ),
                        const PopupMenuItem(
                          value: _ReadingListMenuAction.share,
                          child: Text("Share"),
                        ),
                        if (detail?.attributionUrl != null ||
                            list.metronAttributionUrl != null)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.browser,
                            child: Text("Open in browser"),
                          ),
                        if (list.isMetronImported)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.refresh,
                            child: Text("Refresh from Metron"),
                          ),
                        if (detail == null)
                          PopupMenuItem(
                            value: _ReadingListMenuAction.delete,
                            child: Text(
                              list.isMetronImported
                                  ? "Remove from library"
                                  : "Delete",
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (covers.isEmpty)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              bottom: headerBackdropHeight - sheetTop + 6,
              left: 0,
              right: 0,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // As large as fits between the buttons at the top.
                  final unit = ReadingListCover.sizeFor(1);
                  return Center(
                    child: ReadingListCover(
                      list: list,
                      cardWidth: math
                          .min(
                            (constraints.maxWidth - 112) / unit.width,
                            constraints.maxHeight / unit.height,
                          )
                          .clamp(100, 180),
                      iconSize: 40,
                      radius: AppRadius.smallCover,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOrderedSheet({
    required BuildContext context,
    required LocalReadingList list,
    required List<LocalReadingListItem> items,
    required ReadingListProgress progress,
    required ScrollController scrollController,
    MetronReadingListDetail? detail,
    LocalReadingList? localList,
    MetronReadingListDetailData? metronData,
  }) {
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: LocalReadingListDetailsSheetHeader(
            list: list,
            metronDetail: detail,
            progress: progress,
            favorite: _buildFavorite(localList),
            actions: _buildActionRow(
              list: list,
              localList: localList,
              metronData: metronData,
            ),
          ),
        ),
        if (progress.readCount < progress.totalCount)
          SliverToBoxAdapter(child: _buildUpNext(items)),
        _itemsHeader(list, items, top: DetailLayout.sectionGap),
        if (items.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyContentState(
              icon: Icons.list_alt_rounded,
              message: "This reading list is empty.",
            ),
          )
        else if (ref.watch(listAsCoversProvider(_layoutKey(list))))
          _itemsGrid(items, ordered: true)
        else
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              return ReadingListTimelineTile(items: items, index: index);
            }, childCount: items.length),
          ),
      ],
    );
  }

  static String _layoutKey(LocalReadingList list) => list.isOrdered
      ? ListLayoutKeys.orderedReadingList
      : ListLayoutKeys.readingList;

  /// How many there are, and the button to show them as covers or rows.
  Widget _itemsHeader(
    LocalReadingList list,
    List<LocalReadingListItem> items, {
    double top = 0,
  }) => SliverToBoxAdapter(
    child: SpacedPadding(
      padding: EdgeInsets.only(top: top, bottom: 4),
      child: SizedBox(
        height: 52,
        child: ListHeader(
          count: items.length,
          unit: list.contentType == ListContentType.series ? "series" : "issue",
          pluralUnit: list.contentType == ListContentType.series
              ? "series"
              : null,
          padding: const EdgeInsets.symmetric(horizontal: DetailLayout.margin),
          layoutKey: items.isEmpty ? null : _layoutKey(list),
        ),
      ),
    ),
  );

  Widget _itemsGrid(
    List<LocalReadingListItem> items, {
    required bool ordered,
  }) => SliverSpacedPadding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    sliver: SliverGrid(
      gridDelegate: ReadingListGridItem.gridDelegate(context),
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = items[index];
        return ReadingListGridItem(
          item: item,
          position: ordered ? index + 1 : null,
          onTap: () => _openItemDetails(item),
        );
      }, childCount: items.length),
    ),
  );

  Widget _buildUnorderedSheet({
    required BuildContext context,
    required LocalReadingList list,
    required List<LocalReadingListItem> items,
    required ReadingListProgress progress,
    required ScrollController scrollController,
    LocalReadingList? localList,
    MetronReadingListDetailData? metronData,
  }) {
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: LocalReadingListDetailsSheetHeader(
            list: list,
            progress: progress,
            favorite: _buildFavorite(localList),
            actions: _buildActionRow(
              list: list,
              localList: localList,
              metronData: metronData,
            ),
          ),
        ),
        _itemsHeader(list, items, top: 8),
        if (items.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyContentState(
              icon: Icons.grid_view_rounded,
              message: "This reading list is empty.",
            ),
          )
        else if (ref.watch(listAsCoversProvider(_layoutKey(list))))
          _itemsGrid(items, ordered: false)
        else
          SliverSpacedPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return ReadingListItemRow(
                  item: item,
                  isFirst: index == 0,
                  isLast: index == items.length - 1,
                );
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lists = ref.watch(localReadingListsProvider);
    final allLocalLists = lists.value ?? const <LocalReadingList>[];

    final metronId = _resolvedMetronId;
    final localList =
        allLocalLists.where((l) => l.id == widget.listId).firstOrNull ??
        (metronId == null
            ? null
            : allLocalLists
                  .where((l) => l.metronSourceId == metronId)
                  .firstOrNull);

    if (localList != null) {
      if (!_wasChecked) {
        _wasChecked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _lists.refreshIfStale(localList);
        });
      }
      return _buildPage(localList, localList: localList);
    }

    if (!lists.hasValue && !lists.hasError) return const _Skeleton();
    if (metronId == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const AsyncStatePanel.empty(
          icon: Icons.search_off_outlined,
          message: "Reading list not found",
        ),
      );
    }

    return ref
        .watch(metronReadingListDetailProvider(metronId))
        .when(
          skipLoadingOnReload: true,
          loading: () => const _Skeleton(),
          error: (error, _) => Scaffold(
            appBar: AppBar(),
            body: AsyncStatePanel.fromFailure(
              failure: ErrorMapper.fromException(error),
              onRetry: () =>
                  ref.invalidate(metronReadingListDetailProvider(metronId)),
            ),
          ),
          data: (data) => _buildPage(data.asList, metronData: data),
        );
  }

  Widget _buildPage(
    LocalReadingList list, {
    LocalReadingList? localList,
    MetronReadingListDetailData? metronData,
  }) {
    final progress = ref.watch(readingListProgressProvider(list));
    return Scaffold(
      body: Stack(
        children: [
          _buildHeader(list, metronData?.detail),
          DraggableScrollableSheet(
            initialChildSize: DetailLayout.sheetSize,
            minChildSize: DetailLayout.sheetSize,
            maxChildSize: DetailLayout.sheetMaxSize,
            snap: true,
            snapSizes: const [
              DetailLayout.sheetSize,
              DetailLayout.sheetMaxSize,
            ],
            builder: (context, scrollController) => Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: DetailLayout.sheetRadius,
              clipBehavior: Clip.antiAlias,
              child: list.isOrdered
                  ? _buildOrderedSheet(
                      context: context,
                      list: list,
                      items: list.items,
                      progress: progress,
                      scrollController: scrollController,
                      detail: metronData?.detail,
                      localList: localList,
                      metronData: metronData,
                    )
                  : _buildUnorderedSheet(
                      context: context,
                      list: list,
                      items: list.items,
                      progress: progress,
                      scrollController: scrollController,
                      localList: localList,
                      metronData: metronData,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mirrors the page: the covers, the title, its actions, and the first rows.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return DetailScreenSkeleton(
      // The wall of the loaded page, without its covers yet.
      header: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: surface),
          ShimmerWidget(
            child: ReadingListWall(
              covers: const [],
              tileWidth: AppSpacing.of(context).cover(64),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  surface.withValues(alpha: 0.75),
                  Colors.transparent,
                  surface.withValues(alpha: 0.75),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ],
      ),
      body: ShimmerWidget(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(height: 26, width: 260, borderRadius: 6),
            const VGap(10),
            const SkeletonBox(height: 14, width: 180, borderRadius: 4),
            const VGap(16),
            const SkeletonBox(height: 52, borderRadius: AppRadius.cover),
            const VGap(24),
            const Row(
              children: [
                SkeletonBox(height: 22, width: 90, borderRadius: 4),
                Spacer(),
                SkeletonBox(width: 36, height: 36, borderRadius: 18),
              ],
            ),
            const VGap(16),
            for (var i = 0; i < 4; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: GroupedSurface.gap),
                child: Row(
                  spacing: 8,
                  children: [
                    SkeletonBox(width: 32, height: 32, borderRadius: 16),
                    Expanded(
                      child: SkeletonBox(
                        height: 114,
                        borderRadius: AppRadius.inner,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
