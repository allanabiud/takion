import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_card.dart";
import "package:takion/src/presentation/features/publishers/providers/publisher_details_provider.dart";
import "package:takion/src/presentation/features/publishers/providers/publisher_series_list_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_card.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class PublisherDetailsScreen extends ConsumerStatefulWidget {
  const PublisherDetailsScreen({
    super.key,
    @pathParam required this.publisherId,
    this.initialImageUrl,
  });

  final int publisherId;
  final String? initialImageUrl;

  @override
  ConsumerState<PublisherDetailsScreen> createState() =>
      _PublisherDetailsScreenState();
}

class _PublisherDetailsScreenState extends ConsumerState<PublisherDetailsScreen>
    with
        ResourceUrlActions<PublisherDetails>,
        DetailRefreshActions<PublisherDetails> {
  @override
  String? resourceUrlOf(PublisherDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "publisher";

  @override
  String shareSubjectOf(PublisherDetails details) => details.name;

  @override
  String get entityLabel => "Publisher";

  @override
  Future<PublisherDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getPublisherDetails(widget.publisherId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(publisherDetailsProvider(widget.publisherId));
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(
      publisherDetailsProvider(widget.publisherId),
    );

    return DetailScreenShell<PublisherDetails>(
      asyncValue: detailsAsync,
      entityId: widget.publisherId,
      entityType: "publisher",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "publisher-image-${d.id}",
      toTitle: (d) => d.name,
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      heroWidth: 160,
      heroHeight: 240,
      heroFit: BoxFit.cover,
      heroImageAlignment: Alignment.center,
      sheetContentBuilder: (context, d, ref) =>
          _buildPublisherSheetSlivers(d, context, ref),
    );
  }

  Iterable<Widget> _buildPublisherSheetSlivers(
    PublisherDetails details,
    BuildContext context,
    WidgetRef ref,
  ) sync* {
    if (details.desc?.trim() case final description?
        when description.isNotEmpty) {
      yield DetailSection(
        child: ExpandableDescription(description: description),
      );
    }
    if (ref
            .watch(publisherSeriesProvider((publisherId: details.id, page: 1)))
            .value
            ?.results
            .isNotEmpty ??
        true) {
      yield DetailSection(
        fullWidth: true,
        child: _PublisherSeriesSection(publisherId: details.id),
      );
    }
    if (details.founded != null ||
        (details.country?.trim().isNotEmpty ?? false)) {
      yield DetailSection(
        child: DetailsPropertyCard(
          items: [
            DetailPropertyItem(
              label: "Founded",
              value: details.founded?.toString(),
              icon: Icons.calendar_today_outlined,
            ),
            DetailPropertyItem(
              label: "Country",
              value: details.country,
              icon: Icons.language,
            ),
          ],
        ),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        entity: DatabaseEntity.publisher,
        metronId: details.id,
        metronUrl: details.resourceUrl,
        comicVineId: details.cvId,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}

class _PublisherSeriesSection extends ConsumerWidget {
  const _PublisherSeriesSection({required this.publisherId});

  final int publisherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesAsync = ref.watch(
      publisherSeriesProvider((publisherId: publisherId, page: 1)),
    );

    return seriesAsync.when(
      loading: () => DetailCardStrip(
        title: "Series",
        height: IssueCard.heightFor(context, titles: const ["Series"]),
        spacing: 8,
        itemCount: 4,
        itemBuilder: (_, _) =>
            const ShimmerWidget.gaps(child: IssueCardSkeleton()),
      ),
      error: (_, _) => TitledSection(
        title: "Series",
        headerMargin: DetailLayout.margin,
        child: AsyncStatePanel.error(
          errorMessage: "Failed to load series",
          onRetry: () => ref.invalidate(
            publisherSeriesProvider((publisherId: publisherId, page: 1)),
          ),
        ),
      ),
      data: (page) {
        if (page.results.isEmpty) return const SizedBox.shrink();

        final shown = page.results.take(5).toList();
        return DetailCardStrip(
          title: "Series",
          count: page.count,
          onViewAll: () =>
              context.pushRoute(PublisherSeriesRoute(publisherId: publisherId)),
          height: SeriesCard.heightFor(context, series: shown),
          spacing: 8,
          itemCount: shown.length,
          itemBuilder: (context, index) {
            final series = shown[index];
            return SeriesCard(
              series: series,
              onTap: () =>
                  context.pushRoute(SeriesDetailsRoute(seriesId: series.id)),
            );
          },
        );
      },
    );
  }
}
