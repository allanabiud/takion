import "dart:math" as math;
import "dart:ui";

import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_details_sheet.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_details_skeleton.dart";
import "package:takion/src/presentation/features/issues/issue_details/providers/issue_series_navigation_provider.dart";
import "package:takion/src/presentation/features/issues/issue_details/widgets/issue_cover_carousel.dart";
import "package:takion/src/presentation/features/issues/issue_share_util.dart";
import "package:takion/src/presentation/features/issues/providers/issue_details_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/series_subscription_toggle.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/add_to_local_reading_list_bottom_sheet.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class IssueDetailsScreen extends ConsumerStatefulWidget {
  const IssueDetailsScreen({
    super.key,
    @pathParam required this.issueId,
    this.initialImageUrl,
  });

  final int issueId;
  final String? initialImageUrl;

  @override
  ConsumerState<IssueDetailsScreen> createState() => _IssueDetailsScreenState();
}

class _IssueDetailsScreenState extends ConsumerState<IssueDetailsScreen>
    with
        ResourceUrlActions<IssueDetails>,
        FavoriteToggleActions,
        DetailRefreshActions<IssueDetails> {
  @override
  String? resourceUrlOf(IssueDetails issue) => issue.resourceUrl;

  @override
  String get resourceLabel => "issue";

  @override
  String shareSubjectOf(IssueDetails issue) => issueDisplayTitle(issue);

  @override
  String get entityLabel => "Issue";

  @override
  Future<IssueDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getIssueDetails(_currentIssueId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(issueDetailsProvider(_currentIssueId));
  }

  late int _currentIssueId;
  int _slideDirection = 0;
  String? _currentCoverUrl;
  IssueDetails? _lastLoadedIssue;
  bool? _optimisticFavorite;

  @override
  void initState() {
    super.initState();
    _currentIssueId = widget.issueId;
    _currentCoverUrl = widget.initialImageUrl;
  }

  void _navigateToIssue(
    int newIssueId, {
    required int direction,
    String? targetCoverUrl,
  }) {
    if (_currentIssueId == newIssueId) return;
    setState(() {
      _optimisticFavorite = null;
      _slideDirection = direction;
      _currentIssueId = newIssueId;
      if (targetCoverUrl != null && targetCoverUrl.isNotEmpty) {
        _currentCoverUrl = targetCoverUrl;
      }
    });
  }

  String _displayTitle(IssueDetails issue) {
    final seriesName = issue.series?.name.trim();
    final issueNumber = issue.number.trim();
    final storyTitle = issue.title?.trim();

    String baseName;
    if (seriesName != null && seriesName.isNotEmpty && issueNumber.isNotEmpty) {
      baseName = "$seriesName #$issueNumber";
    } else if (issue.names.isNotEmpty && issue.names.first.trim().isNotEmpty) {
      baseName = issue.names.first.trim();
    } else {
      baseName = issueNumber.isNotEmpty ? "Issue #$issueNumber" : "Issue";
    }

    if (storyTitle != null && storyTitle.isNotEmpty) {
      return "$baseName: $storyTitle";
    }

    return baseName;
  }

  List<String> _coverImages(IssueDetails issue) {
    final images = <String>[];
    final mainImage = issue.image?.trim();
    if (mainImage != null && mainImage.isNotEmpty) {
      images.add(mainImage);
    }

    for (final variant in issue.variants) {
      final image = variant.image?.trim();
      if (image != null && image.isNotEmpty && !images.contains(image)) {
        images.add(image);
      }
    }

    return images;
  }

  List<String> _coverLabels(IssueDetails issue, List<String> images) {
    final labels = <String>[];
    final mainImage = issue.image?.trim();

    for (final image in images) {
      if (mainImage != null && mainImage.isNotEmpty && image == mainImage) {
        labels.add("Main cover");
        continue;
      }

      final variant = issue.variants.firstWhere(
        (item) => (item.image?.trim() ?? "") == image,
        orElse: () => const IssueDetailsVariant(),
      );
      final variantName = variant.name?.trim();
      labels.add(
        variantName != null && variantName.isNotEmpty ? variantName : "Variant",
      );
    }

    return labels;
  }

  List<String> _coverCaptions(IssueDetails issue, List<String> images) {
    final captions = <String>[];
    final mainImage = issue.image?.trim();

    for (final image in images) {
      if (mainImage != null && mainImage.isNotEmpty && image == mainImage) {
        final mainPrice = issue.price?.trim();
        captions.add(
          mainPrice != null && mainPrice.isNotEmpty
              ? "Main cover • \$$mainPrice"
              : "Main cover",
        );
        continue;
      }

      final variant = issue.variants.firstWhere(
        (item) => (item.image?.trim() ?? "") == image,
        orElse: () => const IssueDetailsVariant(),
      );
      final variantName = variant.name?.trim();
      final variantPrice = variant.price?.trim();

      final hasName = variantName != null && variantName.isNotEmpty;
      final hasPrice = variantPrice != null && variantPrice.isNotEmpty;

      if (hasName && hasPrice) {
        captions.add("$variantName • \$$variantPrice");
      } else if (hasName) {
        captions.add(variantName);
      } else if (hasPrice) {
        captions.add("Variant • \$$variantPrice");
      } else {
        captions.add("Variant");
      }
    }

    return captions;
  }

  void _openCoverGallery(IssueDetails issue) {
    final images = _coverImages(issue);
    if (images.isEmpty) return;
    final labels = _coverLabels(issue, images);
    final captions = _coverCaptions(issue, images);

    context.pushRoute(
      IssueCoverGalleryRoute(
        imageUrls: images,
        imageLabels: labels,
        imageCaptions: captions,
        initialIndex: 0,
        title: _displayTitle(issue),
        heroTag: "issue-cover-$_currentIssueId",
      ),
    );
  }

  void _navigateToSeries(IssueDetails issue) {
    final series = issue.series;
    final seriesName = series?.name.trim();
    if (series == null || seriesName == null || seriesName.isEmpty) {
      TakionAlerts.noLinkedSeriesForIssue(context);
      return;
    }

    context.pushRoute(SeriesDetailsRoute(seriesId: series.id));
  }

  Future<void> toggleFavorite() async {
    final dbFavorite =
        ref.read(isIssueFavoriteProvider(_currentIssueId)).asData?.value ==
        true;
    final current = _optimisticFavorite ?? dbFavorite;
    final next = !current;
    setState(() => _optimisticFavorite = next);

    try {
      await toggleFavoriteWithUndo(
        context,
        isFavorite: Future.value(current),
        toggle: () async {
          final repository = ref.read(favoritesRepositoryProvider);
          await repository.toggleIssueFavorite(_currentIssueId);
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _optimisticFavorite = current);
      }
    }
  }

  Future<void> _setSeriesSubscription(bool enabled, int seriesId) async {
    await toggleSeriesSubscription(
      context: context,
      container: ref.container,
      enabled: enabled,
      seriesId: seriesId,
    );
  }

  @override
  Widget build(BuildContext context) => RouteArrival(
    isReady:
        _lastLoadedIssue != null ||
        ref.watch(issueDetailsProvider(_currentIssueId)).hasValue,
    builder: _buildPage,
  );

  Widget _buildPage(
    BuildContext context,
    bool showContent,
    GlobalKey coverKey,
  ) {
    final theme = Theme.of(context);
    final issueAsync = ref.watch(issueDetailsProvider(_currentIssueId));
    final dbFavorite =
        ref.watch(isIssueFavoriteProvider(_currentIssueId)).asData?.value ==
        true;
    if (_optimisticFavorite != null && _optimisticFavorite == dbFavorite) {
      _optimisticFavorite = null;
    }
    final isFavorite = _optimisticFavorite ?? dbFavorite;

    final issue = issueAsync.asData?.value;
    final isCurrentData = issue != null && issue.id == _currentIssueId;
    if (isCurrentData) {
      _lastLoadedIssue = issue;
      if (issue.image != null && issue.image!.trim().isNotEmpty) {
        _currentCoverUrl = issue.image;
      }
    }

    final displayIssue = isCurrentData ? issue : _lastLoadedIssue;
    final seriesId = displayIssue?.series?.id ?? issue?.series?.id;

    final subscriptionAsync = seriesId != null
        ? ref.watch(seriesSubscriptionProvider(seriesId))
        : const AsyncValue.data(null);
    final isSubscribed = subscriptionAsync.asData?.value?.isActive ?? false;

    final navAsync = seriesId == null
        ? const AsyncValue<IssueSeriesNavResult>.data(IssueSeriesNavResult())
        : ref.watch(
            issueSeriesNavigationProvider(
              IssueSeriesNavArgs(seriesId: seriesId, issueId: _currentIssueId),
            ),
          );
    final navResult = navAsync.asData?.value;
    final previousIssueId = navResult?.previousIssueId;
    final nextIssueId = navResult?.nextIssueId;
    final previousImageUrl = navResult?.previousImageUrl;
    final nextImageUrl = navResult?.nextImageUrl;

    if (displayIssue == null || !showContent) {
      return Scaffold(
        body: issueAsync.when(
          loading: () => IssueDetailsSkeleton(
            coverKey: coverKey,
            issueId: _currentIssueId,
            imageUrl: _currentCoverUrl ?? widget.initialImageUrl,
          ),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: AsyncStatePanel.fromFailure(
              failure: ErrorMapper.fromException(error),
              onRetry: () {
                ref.invalidate(issueDetailsProvider(_currentIssueId));
              },
            ),
          ),
          data: (_) => IssueDetailsSkeleton(
            coverKey: coverKey,
            issueId: _currentIssueId,
            imageUrl: _currentCoverUrl ?? widget.initialImageUrl,
          ),
        ),
      );
    }

    final screenHeight = MediaQuery.sizeOf(context).height;
    final topPadding = MediaQuery.paddingOf(context).top;
    final sheetTop = screenHeight * (1.0 - DetailLayout.sheetSize);
    final headerBackdropHeight = math.max(350.0, sheetTop + 48);

    return Scaffold(
      body: SheetCoverScope(
        child: Stack(
          children: [
            SizedBox(
              height: headerBackdropHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.of(
                      context,
                      const Duration(milliseconds: 400),
                    ),
                    switchInCurve: Curves.easeIn,
                    switchOutCurve: Curves.easeOut,
                    child: KeyedSubtree(
                      key: ValueKey(_currentCoverUrl ?? _currentIssueId),
                      child: SizedBox.expand(
                        child:
                            (_currentCoverUrl != null &&
                                _currentCoverUrl!.trim().isNotEmpty)
                            ? ImageFiltered(
                                imageFilter: ImageFilter.blur(
                                  sigmaX: 8,
                                  sigmaY: 8,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: _currentCoverUrl!,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 720,
                                ),
                              )
                            : ColoredBox(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                              ),
                      ),
                    ),
                  ),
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
                    top: topPadding + 6.0,
                    bottom: (headerBackdropHeight - sheetTop) + 18.0,
                    left: 0,
                    right: 0,
                    child: SheetCoverHero(
                      child: Center(
                        child: IssueCoverCarousel(
                          key: coverKey,
                          currentIssueId: _currentIssueId,
                          currentImageUrl:
                              _currentCoverUrl ??
                              (isCurrentData ? issue.image : null),
                          slideDirection: _slideDirection,
                          previousIssueId: previousIssueId,
                          nextIssueId: nextIssueId,
                          previousImageUrl: previousImageUrl,
                          nextImageUrl: nextImageUrl,
                          onPrevious: previousIssueId == null
                              ? null
                              : () => _navigateToIssue(
                                  previousIssueId,
                                  direction: -1,
                                  targetCoverUrl: previousImageUrl,
                                ),
                          onNext: nextIssueId == null
                              ? null
                              : () => _navigateToIssue(
                                  nextIssueId,
                                  direction: 1,
                                  targetCoverUrl: nextImageUrl,
                                ),
                          onTapCover: isCurrentData
                              ? () => _openCoverGallery(displayIssue)
                              : null,
                        ),
                      ),
                    ),
                  ),
                  if (isCurrentData && _coverImages(issue).length > 1)
                    Positioned(
                      right: 12,
                      bottom: (headerBackdropHeight - sheetTop) + 18.0,
                      child: _CoverCount(
                        count: _coverImages(issue).length,
                        onTap: () => _openCoverGallery(displayIssue),
                      ),
                    ),
                  // Below the menu, where it stays clear of the cover.
                  Positioned(
                    top: topPadding + kToolbarHeight,
                    right: 8,
                    child: _RefreshStatus(
                      isRefreshing: issueAsync.isLoading && issueAsync.hasValue,
                      hasFailed: issueAsync.hasError,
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
                        child: BackButton(
                          style: detailHeaderIconButtonStyle(theme),
                        ),
                      ),
                      actions: [
                        SpacedPadding(
                          padding: context.spaced(
                            const EdgeInsets.only(right: 8),
                          ),
                          child: Center(
                            child: EntityDetailActions(
                              style: detailHeaderIconButtonStyle(theme),
                              onRefresh: isCurrentData
                                  ? () => refreshDetails(context)
                                  : null,
                              isSubscribed: isSubscribed,
                              onToggleSubscription:
                                  isCurrentData && seriesId != null
                                  ? () => _setSeriesSubscription(
                                      !isSubscribed,
                                      seriesId,
                                    )
                                  : null,
                              onAddToReadingList: isCurrentData
                                  ? () => AddToLocalReadingListBottomSheet.show(
                                      context: context,
                                      ids: [_currentIssueId],
                                      isSeries: false,
                                    )
                                  : null,
                              onShare: () =>
                                  shareResourceUrl(context, displayIssue),
                              onOpenInBrowser: () => openResourceUrlInBrowser(
                                context,
                                displayIssue,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
                return AnimatedSwitcher(
                  duration: AppMotion.of(
                    context,
                    const Duration(milliseconds: 250),
                  ),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey(_currentIssueId),
                    child: IssueDetailsSheet(
                      scrollController: scrollController,
                      issue: displayIssue,
                      issueId: _currentIssueId,
                      isLoaded: isCurrentData,
                      displayTitle: _displayTitle(displayIssue),
                      isSubscribed: isCurrentData && isSubscribed,
                      onNavigateToSeries: isCurrentData
                          ? () => _navigateToSeries(displayIssue)
                          : null,
                      isFavorite: isCurrentData && isFavorite,
                      onToggleFavorite: isCurrentData ? toggleFavorite : null,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens all covers of the issue and shows how many there are, beside the one
/// that is showing.
class _CoverCount extends StatelessWidget {
  const _CoverCount({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      label: "See all $count covers",
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.85),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(
                    Icons.filter_none_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  Text(
                    "$count",
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows that the issue is being updated, or that this failed and the stored
/// copy is shown.
class _RefreshStatus extends StatelessWidget {
  const _RefreshStatus({required this.isRefreshing, required this.hasFailed});

  final bool isRefreshing;
  final bool hasFailed;

  @override
  Widget build(BuildContext context) {
    if (!isRefreshing && !hasFailed) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;

    return Tooltip(
      message: isRefreshing ? "Updating" : "Offline copy",
      child: SizedBox(
        width: 40,
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  (isRefreshing
                          ? colors.surfaceContainerHigh
                          : colors.errorContainer)
                      .withValues(alpha: 0.85),
            ),
            child: isRefreshing
                ? const StarLoader()
                : Icon(
                    Icons.cloud_off_outlined,
                    size: 14,
                    color: colors.onErrorContainer,
                  ),
          ),
        ),
      ),
    );
  }
}
