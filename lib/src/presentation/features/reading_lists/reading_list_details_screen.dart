import "dart:math" as math;
import "dart:ui" show ImageFilter;

import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/sharing/reading_list_sharing_service.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/add_local_reading_list_items_bottom_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/local_reading_list_details_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_cover.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_grid_item.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_timeline_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:url_launcher/url_launcher.dart";
import "package:uuid/uuid.dart";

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

enum _ReadingListMenuAction { edit, share, browser, refresh, delete }

class _ReadingListDetailsScreenState
    extends ConsumerState<ReadingListDetailsScreen>
    with FavoriteToggleActions, ResourceUrlActions<MetronReadingListDetail> {
  bool _isLoadingFollow = false;
  bool _isAddingMissingToWishlist = false;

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

  Future<void> _followMetronList(MetronReadingListDetailData data) async {
    setState(() => _isLoadingFollow = true);
    try {
      final detail = data.detail;
      final items = data.items;

      final readingListItems = items.map((item) {
        return LocalReadingListItem(
          targetId: "issue-${item.issueId}",
          isSeries: false,
          role: ItemRole.standard,
          isRead: false,
          seriesName: item.seriesName,
          seriesVolume: item.seriesVolume,
          issueNumber: item.issueNumber,
          seriesId: item.seriesId,
          yearBegan: item.yearBegan,
          coverDate: item.coverDate,
          storeDate: item.storeDate,
        );
      }).toList();

      final now = DateTime.now().toUtc();
      final list = LocalReadingList(
        id: const Uuid().v4(),
        title: detail.name,
        description: detail.desc ?? "",
        isOrdered: true,
        contentType: ListContentType.issue,
        createdAt: now,
        updatedAt: now,
        items: readingListItems,
        metronSourceId: _resolvedMetronId,
        metronAttributionSource: detail.attributionSource,
        metronAttributionUrl: detail.attributionUrl,
        metronImageUrl: detail.image,
        metronListType: detail.listType,
        lastSyncedAt: now,
      );

      await ref.read(localReadingListsProvider.notifier).addList(list);

      if (mounted) {
        TakionAlerts.success(context, "Reading list followed & cached offline");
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

    if (confirmed == true) {
      await ref.read(localReadingListsProvider.notifier).deleteList(list.id);
      if (context.mounted) {
        TakionAlerts.success(context, successText);
        context.router.pop();
      }
    }
  }

  Future<void> _addMissingIssuesToWishlist(
    List<LocalReadingListItem> items,
  ) async {
    setState(() => _isAddingMissingToWishlist = true);
    try {
      final statusMap = await ref.read(collectionIssueStatusMapProvider.future);
      final wishlistRepo = ref.read(localWishlistRepositoryProvider);

      final missingIssueIds = <int>[];
      for (final item in items) {
        if (item.isSeries) continue;
        final id = int.tryParse(item.targetId.replaceAll(RegExp(r"^.*-"), ""));
        if (id == null || id <= 0) continue;

        final status = statusMap[id];
        final isCollected =
            status != null && (status.isCollected || status.isRead);
        final isWishlisted = status != null && status.isWishlisted;

        if (!isCollected && !isWishlisted) {
          missingIssueIds.add(id);
        }
      }

      if (missingIssueIds.isEmpty) {
        if (mounted) {
          TakionAlerts.info(
            context,
            "All issues are already in your collection or wishlist!",
          );
        }
        return;
      }

      int addedCount = 0;
      for (final issueId in missingIssueIds) {
        await wishlistRepo.addToWishList(issueId: issueId);
        addedCount++;
      }

      if (mounted) {
        TakionAlerts.success(
          context,
          "Added $addedCount missing ${addedCount == 1 ? 'issue' : 'issues'} to wishlist",
        );
      }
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

  Future<void> _refreshMetronReadingListData(int metronId) async {
    try {
      final newDetail = await ref
          .read(catalogRepositoryProvider)
          .getReadingListDetail(metronId, forceRefresh: true);
      final newItems = await ref
          .read(catalogRepositoryProvider)
          .getReadingListItems(metronId);
      final newData = MetronReadingListDetailData(
        detail: newDetail,
        items: newItems,
      );
      final currentData = ref
          .read(metronReadingListDetailProvider(metronId))
          .asData
          ?.value;
      if (currentData != newData) {
        ref.invalidate(metronReadingListDetailProvider(metronId));
      }
      if (mounted) {
        TakionAlerts.success(context, "Reading list refreshed");
      }
    } catch (e) {
      if (mounted) {
        TakionAlerts.error(context, "Failed to refresh reading list");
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
          tooltip: "Share",
          onPressed: () => ref
              .read(readingListSharingServiceProvider)
              .shareReadingList(list),
        ),
      ],
    );
  }

  Widget _buildUpNext(List<LocalReadingListItem> items) {
    LocalReadingListItem? nextItem;

    for (int i = 0; i < items.length; i++) {
      final it = items[i];
      final readAsync = ref.watch(
        readingListItemEffectiveReadStatusProvider(it),
      );
      final isRead = readAsync.value ?? it.isRead;
      if (!isRead) {
        nextItem = it;
        break;
      }
    }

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

    final screenHeight = MediaQuery.sizeOf(context).height;
    final sheetTop = screenHeight * (1.0 - DetailLayout.sheetSize);
    final headerBackdropHeight = math.max(350.0, sheetTop + 48);

    return SizedBox(
      height: headerBackdropHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (firstCoverUrl != null && firstCoverUrl.isNotEmpty)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: CachedNetworkImage(
                imageUrl: firstCoverUrl,
                fit: BoxFit.cover,
                memCacheWidth: 720,
              ),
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
                              ref
                                  .read(readingListSharingServiceProvider)
                                  .shareReadingList(list);
                            }
                          case _ReadingListMenuAction.browser:
                            final url =
                                detail?.attributionUrl ??
                                list.metronAttributionUrl;
                            if (url != null) {
                              final uri = Uri.tryParse(url);
                              if (uri != null) await launchUrl(uri);
                            }
                          case _ReadingListMenuAction.refresh:
                            final mId = _resolvedMetronId;
                            if (mId != null) {
                              await _refreshMetronReadingListData(mId);
                            }
                          case _ReadingListMenuAction.delete:
                            _confirmDelete(context, list);
                        }
                      },
                      itemBuilder: (context) => [
                        if (!list.isMetronImported && detail == null)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.edit,
                            child: Text("Edit"),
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
                        if (_resolvedMetronId != null)
                          const PopupMenuItem(
                            value: _ReadingListMenuAction.refresh,
                            child: Text("Refresh from Metron"),
                          ),
                        if (list.id.isNotEmpty && !list.id.startsWith("temp-"))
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
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            bottom: headerBackdropHeight - sheetTop + 6,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                height: 210,
                child: ReadingListCover(
                  list: list,
                  coverWidth: 140,
                  edgeWidth: 28,
                  iconSize: 40,
                  corners: BorderRadius.circular(AppRadius.cover),
                ),
              ),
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
    required double progress,
    required int readCount,
    required int totalCount,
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
            readCount: readCount,
            totalCount: totalCount,
            favorite: _buildFavorite(localList),
            actions: _buildActionRow(
              list: list,
              localList: localList,
              metronData: metronData,
            ),
          ),
        ),
        if (items.isNotEmpty && progress < 1.0)
          SliverToBoxAdapter(child: _buildUpNext(items)),
        SliverToBoxAdapter(
          child: SpacedPadding(
            padding: const EdgeInsets.fromLTRB(
              DetailLayout.margin,
              DetailLayout.sectionGap,
              DetailLayout.margin,
              4,
            ),
            child: SectionHeader(
              title: list.contentType == ListContentType.series
                  ? "Series"
                  : "Issues",
              count: items.length,
            ),
          ),
        ),
        if (items.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyContentState(
              icon: Icons.list_alt_rounded,
              message: "This reading list is empty.",
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              return ReadingListTimelineTile(items: items, index: index);
            }, childCount: items.length),
          ),
      ],
    );
  }

  Widget _buildUnorderedSheet({
    required BuildContext context,
    required LocalReadingList list,
    required List<LocalReadingListItem> items,
    required double progress,
    required int readCount,
    required int totalCount,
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
            readCount: readCount,
            totalCount: totalCount,
            favorite: _buildFavorite(localList),
            actions: _buildActionRow(
              list: list,
              localList: localList,
              metronData: metronData,
            ),
          ),
        ),
        if (items.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyContentState(
              icon: Icons.grid_view_rounded,
              message: "This reading list is empty.",
            ),
          )
        else
          SliverSpacedPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid(
              gridDelegate: ReadingListGridItem.gridDelegate(context),
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = items[index];
                return ReadingListGridItem(
                  item: item,
                  onTap: () => _openItemDetails(item),
                  isEditing: false,
                  isSelected: false,
                  onRemove: null,
                );
              }, childCount: items.length),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allLocalLists =
        ref.watch(localReadingListsProvider).value ??
        const <LocalReadingList>[];

    LocalReadingList? localList;
    if (widget.listId != null) {
      localList = allLocalLists.cast<LocalReadingList?>().firstWhere(
        (l) => l?.id == widget.listId,
        orElse: () => null,
      );
    }
    if (localList == null && _resolvedMetronId != null) {
      localList = allLocalLists.cast<LocalReadingList?>().firstWhere(
        (l) => l?.metronSourceId == _resolvedMetronId,
        orElse: () => null,
      );
    }

    if (localList != null) {
      final displayItems = localList.items;
      final statusAsync = ref.watch(
        readingListEffectiveStatusProvider(localList),
      );
      final status =
          statusAsync.value ??
          (readCount: 0, totalCount: displayItems.length, progress: 0.0);

      return Scaffold(
        body: Stack(
          children: [
            _buildHeader(localList, null),
            DraggableScrollableSheet(
              initialChildSize: DetailLayout.sheetSize,
              minChildSize: DetailLayout.sheetSize,
              maxChildSize: DetailLayout.sheetMaxSize,
              snap: true,
              snapSizes: const [
                DetailLayout.sheetSize,
                DetailLayout.sheetMaxSize,
              ],
              builder: (context, scrollController) {
                return Material(
                  color: theme.colorScheme.surface,
                  borderRadius: DetailLayout.sheetRadius,
                  clipBehavior: Clip.antiAlias,
                  child: localList!.isOrdered
                      ? _buildOrderedSheet(
                          context: context,
                          list: localList,
                          items: displayItems,
                          progress: status.progress,
                          readCount: status.readCount,
                          totalCount: status.totalCount,
                          scrollController: scrollController,
                          localList: localList,
                        )
                      : _buildUnorderedSheet(
                          context: context,
                          list: localList,
                          items: displayItems,
                          progress: status.progress,
                          readCount: status.readCount,
                          totalCount: status.totalCount,
                          scrollController: scrollController,
                          localList: localList,
                        ),
                );
              },
            ),
          ],
        ),
      );
    }

    final metronId = _resolvedMetronId;
    if (metronId == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const AsyncStatePanel.empty(
          icon: Icons.search_off_outlined,
          message: "Reading list not found",
        ),
      );
    }

    final metronAsync = ref.watch(metronReadingListDetailProvider(metronId));

    return metronAsync.when(
      loading: () => const _Skeleton(),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: AsyncStatePanel.fromFailure(
          failure: ErrorMapper.fromException(error),
          onRetry: () =>
              ref.invalidate(metronReadingListDetailProvider(metronId)),
        ),
      ),
      data: (data) {
        final detail = data.detail;
        final items = data.items;

        final readingListItems = items.map((item) {
          return LocalReadingListItem(
            targetId: "issue-${item.issueId}",
            isSeries: false,
            role: ItemRole.standard,
            isRead: false,
            seriesName: item.seriesName,
            seriesVolume: item.seriesVolume,
            issueNumber: item.issueNumber,
            seriesId: item.seriesId,
            yearBegan: item.yearBegan,
            coverDate: item.coverDate,
            storeDate: item.storeDate,
          );
        }).toList();

        final syntheticList = LocalReadingList(
          id: "metron-$metronId",
          title: detail.name,
          description: detail.desc ?? "",
          isOrdered: true,
          contentType: ListContentType.issue,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          items: readingListItems,
          metronSourceId: metronId,
          metronAttributionSource: detail.attributionSource,
          metronAttributionUrl: detail.attributionUrl,
          metronImageUrl: detail.image,
          metronListType: detail.listType,
          lastSyncedAt: DateTime.now(),
        );

        final statusAsync = ref.watch(
          readingListEffectiveStatusProvider(syntheticList),
        );
        final status =
            statusAsync.value ??
            (readCount: 0, totalCount: readingListItems.length, progress: 0.0);

        return Scaffold(
          body: Stack(
            children: [
              _buildHeader(syntheticList, detail),
              DraggableScrollableSheet(
                initialChildSize: DetailLayout.sheetSize,
                minChildSize: DetailLayout.sheetSize,
                maxChildSize: DetailLayout.sheetMaxSize,
                snap: true,
                snapSizes: const [
                  DetailLayout.sheetSize,
                  DetailLayout.sheetMaxSize,
                ],
                builder: (context, scrollController) {
                  return Material(
                    color: theme.colorScheme.surface,
                    borderRadius: DetailLayout.sheetRadius,
                    clipBehavior: Clip.antiAlias,
                    child: _buildOrderedSheet(
                      context: context,
                      list: syntheticList,
                      items: readingListItems,
                      progress: status.progress,
                      readCount: status.readCount,
                      totalCount: status.totalCount,
                      scrollController: scrollController,
                      detail: detail,
                      metronData: data,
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

/// Mirrors the page: the covers, the title, its actions, and the first rows.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => DetailScreenSkeleton(
    header: ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(
        child: ShimmerWidget(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              SkeletonBox(
                width: 140,
                height: 210,
                borderRadius: AppRadius.cover,
              ),
              SkeletonBox(
                width: 28,
                height: 210,
                borderRadius: AppRadius.inner,
              ),
              SkeletonBox(
                width: 28,
                height: 210,
                borderRadius: AppRadius.inner,
              ),
            ],
          ),
        ),
      ),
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
          const SkeletonBox(height: 28, borderRadius: AppRadius.inner),
          const VGap(24),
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
