import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issues_preview_strip.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/reading_lists/add_to_local_reading_list_bottom_sheet.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_details_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_issue_list_provider.dart";
import "package:takion/src/presentation/features/series/series_issue_bulk_actions.dart";
import "package:takion/src/presentation/features/series/widgets/series_associated_card.dart";
import "package:takion/src/presentation/features/series/widgets/series_genres_card.dart";
import "package:takion/src/presentation/features/series/widgets/series_info_card.dart";
import "package:takion/src/presentation/features/series/widgets/series_progress_cards.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class SeriesDetailsScreen extends ConsumerStatefulWidget {
  const SeriesDetailsScreen({
    super.key,
    @pathParam required this.seriesId,
    this.initialImageUrl,
    this.initialFilter,
    this.category,
    this.seriesName,
  });

  final int seriesId;
  final String? initialImageUrl;
  final String? initialFilter;
  final String? category;
  final String? seriesName;

  @override
  ConsumerState<SeriesDetailsScreen> createState() =>
      _SeriesDetailsScreenState();
}

class _SeriesDetailsScreenState extends ConsumerState<SeriesDetailsScreen>
    with
        ResourceUrlActions<SeriesDetails>,
        FavoriteToggleActions,
        DetailRefreshActions<SeriesDetails> {
  @override
  String? resourceUrlOf(SeriesDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "series";

  @override
  String shareSubjectOf(SeriesDetails details) => details.name;

  @override
  String get entityLabel => "Series";

  @override
  Future<SeriesDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getSeriesDetails(widget.seriesId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(seriesDetailsProvider(widget.seriesId));
    ref.invalidate(seriesFullDetailsProvider(widget.seriesId));
    ref.invalidate(seriesIssueListProvider);
    ref.invalidate(
      seriesMissingIssuesProvider(
        SeriesMissingIssuesArgs(seriesId: widget.seriesId),
      ),
    );
  }

  bool _isUpdatingSubscription = false;
  bool? _optimisticSubscribed;
  bool? _optimisticFavorite;

  Future<void> _setSeriesSubscription(bool enabled) async {
    if (_isUpdatingSubscription) return;
    HapticFeedback.lightImpact();
    setState(() {
      _optimisticSubscribed = enabled;
      _isUpdatingSubscription = true;
    });
    try {
      final subscriptionRepository = ref.read(subscriptionRepositoryProvider);
      if (enabled) {
        await subscriptionRepository.subscribe(metronSeriesId: widget.seriesId);
      } else {
        await subscriptionRepository.unsubscribe(widget.seriesId);
        await ref
            .read(pullListRepositoryProvider)
            .deleteEntriesBySeriesId(widget.seriesId);
      }
      if (mounted) {
        (enabled ? TakionAlerts.successWithUndo : TakionAlerts.infoWithUndo)(
          context,
          enabled ? "Subscribed" : "Unsubscribed",
          icon: Icons.notifications,
          actionLabel: "Undo",
          onUndo: () async {
            _setSeriesSubscription(!enabled);
          },
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _optimisticSubscribed = null;
        });
        TakionAlerts.error(context, "Failed to update subscription");
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingSubscription = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final dbFavorite =
        ref.read(isSeriesFavoriteProvider(widget.seriesId)).asData?.value ==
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
          await repository.toggleSeriesFavorite(widget.seriesId);
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _optimisticFavorite = current);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(seriesFullDetailsProvider(widget.seriesId));
    final coverImageAsync = ref.watch(
      seriesCoverImageProvider(widget.seriesId),
    );
    final subscriptionAsync = ref.watch(
      seriesSubscriptionProvider(widget.seriesId),
    );
    final dbSubscribed = subscriptionAsync.asData?.value?.isActive ?? false;
    final isSubscribed = _optimisticSubscribed ?? dbSubscribed;
    final dbFavorite =
        ref.watch(isSeriesFavoriteProvider(widget.seriesId)).asData?.value ==
        true;
    if (_optimisticFavorite != null && _optimisticFavorite == dbFavorite) {
      _optimisticFavorite = null;
    }
    final isFavorite = _optimisticFavorite ?? dbFavorite;

    return Scaffold(
      body: DetailScreenShell<SeriesDetails>(
        asyncValue: detailsAsync,
        entityId: widget.seriesId,
        loadingImageUrl: widget.initialImageUrl,
        entityType: "series",
        showHero: false,
        toImageUrl: (d) => null,
        toHeroTag: (d) => "series-${d.id}",
        toTitle: (d) {
          final name = d.name.replaceAll(RegExp(r"\s*\(\d{4}\)\s*$"), "");
          return d.yearBegan != null ? "$name (${d.yearBegan})" : name;
        },
        toMeta: (d) => [
          if (d.publisher case final publisher?)
            DetailLink(
              label: publisher.name,
              onTap: () => context.pushRoute(
                PublisherDetailsRoute(publisherId: publisher.id),
              ),
            ),
        ],
        toFavorite: (_) => FavoriteToggleButton(
          isFavorite: isFavorite,
          onToggleFavorite: _toggleFavorite,
        ),
        toActions: (d) => _buildActions(d, isSubscribed: isSubscribed),
        onAddToReadingList: () => AddToLocalReadingListBottomSheet.show(
          context: context,
          targetId: "series-${widget.seriesId}",
          isSeries: true,
        ),
        onRefresh: (_) => refreshDetails(context),
        onRetry: () => refreshDetails(context),
        onShare: (d) => shareResourceUrl(context, d),
        onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
        headerBackground: (context, d) => [
          coverImageAsync.when(
            data: (imageUrl) => imageUrl != null
                ? Positioned.fill(
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 720,
                      placeholder: (context, url) => Container(
                        color: Theme.of(context).colorScheme.surface,
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: Theme.of(context).colorScheme.surface,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  )
                : Container(
                    color: Theme.of(context).colorScheme.surface,
                    child: const Icon(Icons.image_outlined, size: 40),
                  ),
            loading: () =>
                Container(color: Theme.of(context).colorScheme.surface),
            error: (_, _) => Container(
              color: Theme.of(context).colorScheme.surface,
              child: const Icon(Icons.error_outline),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.75),
                    Colors.transparent,
                    Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.75),
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
        ],
        sheetContentBuilder: (context, d, ref) {
          final associated = d.associated
              .where((entry) => entry.series.trim().isNotEmpty)
              .toList();
          final issuesAsync = ref.watch(
            seriesIssueListProvider(
              SeriesIssueListArgs(seriesId: widget.seriesId, page: 1),
            ),
          );

          return [
            if (d.issueCount case final total? when total > 0)
              DetailSection(
                child: Column(
                  children: [
                    const SectionHeader(title: "Progress"),
                    const SizedBox(height: 12),
                    SeriesProgressCards(seriesId: d.id, total: total),
                  ],
                ),
              ),
            if (d.description?.trim() case final description?
                when description.isNotEmpty)
              DetailSection(
                child: ExpandableDescription(description: description),
              ),
            if (issuesAsync.value?.results.isNotEmpty ?? true)
              DetailSection(
                fullWidth: true,
                child: IssuesPreviewStrip(
                  issues: issuesAsync.whenData(
                    (page) => page.results.take(10).toList(),
                  ),
                  count: issuesAsync.value?.count,
                  series: (id: widget.seriesId, name: d.name),
                  onViewAll: () => context.pushRoute(
                    SeriesIssuesRoute(seriesId: widget.seriesId),
                  ),
                  onRetry: () => ref.invalidate(seriesIssueListProvider),
                ),
              ),
            DetailSection(child: SeriesInfoCard(details: d)),
            if (associated.isNotEmpty)
              DetailSection(
                child: SeriesAssociatedCard(associated: associated),
              ),
            if (d.genres.isNotEmpty)
              DetailSection(child: SeriesGenresCard(genres: d.genres)),
            DetailSection(
              child: DatabaseIdsSection(
                metronId: d.id,
                comicVineId: d.cvId,
                gcdId: d.gcdId,
                modifiedAt: d.modified,
              ),
            ),
          ];
        },
      ),
    );
  }

  Widget _buildActions(SeriesDetails details, {required bool isSubscribed}) {
    final theme = Theme.of(context);
    final style = detailActionButtonStyle(theme);

    return DetailActionRow(
      primary: FilledButton.icon(
        style: isSubscribed
            ? style.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  theme.colorScheme.primaryContainer,
                ),
                foregroundColor: WidgetStatePropertyAll(
                  theme.colorScheme.onPrimaryContainer,
                ),
              )
            : style,
        onPressed: _isUpdatingSubscription
            ? null
            : () => _setSeriesSubscription(!isSubscribed),
        icon: _isUpdatingSubscription
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                isSubscribed
                    ? Icons.notifications_active
                    : Icons.notifications_outlined,
              ),
        label: Text(isSubscribed ? "Subscribed" : "Subscribe"),
      ),
      secondary: [
        DetailIconAction(
          icon: Icons.playlist_add_check_rounded,
          tooltip: "Bulk actions",
          onPressed: () => showSeriesIssueBulkActionsSheet(
            context: context,
            ref: ref,
            seriesId: widget.seriesId,
            seriesName: details.name,
            seriesYear: details.yearBegan,
          ),
        ),
      ],
    );
  }
}
