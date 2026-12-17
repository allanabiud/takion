import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/imprints/providers/imprint_details_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class ImprintDetailsScreen extends ConsumerStatefulWidget {
  const ImprintDetailsScreen({
    super.key,
    @pathParam required this.imprintId,
    this.initialImageUrl,
  });

  final int imprintId;
  final String? initialImageUrl;

  @override
  ConsumerState<ImprintDetailsScreen> createState() =>
      _ImprintDetailsScreenState();
}

class _ImprintDetailsScreenState extends ConsumerState<ImprintDetailsScreen>
    with
        ResourceUrlActions<ImprintDetails>,
        DetailRefreshActions<ImprintDetails> {
  @override
  String? resourceUrlOf(ImprintDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "imprint";

  @override
  String shareSubjectOf(ImprintDetails details) => details.name;

  @override
  String get entityLabel => "Imprint";

  @override
  Future<ImprintDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getImprintDetails(widget.imprintId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(imprintDetailsProvider(widget.imprintId));
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(imprintDetailsProvider(widget.imprintId));

    return DetailScreenShell<ImprintDetails>(
      asyncValue: detailsAsync,
      entityId: widget.imprintId,
      entityType: "imprint",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "imprint-image-${d.id}",
      toTitle: (d) => d.name,
      toMeta: (d) => [
        if (d.publisher case final publisher?
            when publisher.name.trim().isNotEmpty)
          DetailLink(
            label: publisher.name.trim(),
            onTap: () => context.pushRoute(
              PublisherDetailsRoute(publisherId: publisher.id),
            ),
          ),
      ],
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      heroWidth: 160,
      heroHeight: 240,
      heroFit: BoxFit.cover,
      heroImageAlignment: Alignment.center,
      sheetContentBuilder: (context, d, ref) =>
          _buildImprintSheetSlivers(d, context, ref),
    );
  }

  Iterable<Widget> _buildImprintSheetSlivers(
    ImprintDetails details,
    BuildContext context,
    WidgetRef ref,
  ) sync* {
    if (details.desc?.trim() case final description?
        when description.isNotEmpty) {
      yield DetailSection(
        child: ExpandableDescription(description: description),
      );
    }
    if (details.founded case final founded?) {
      yield DetailSection(
        child: DetailsPropertyCard(
          items: [
            DetailPropertyItem(
              label: "Founded",
              value: "$founded",
              icon: Icons.calendar_today_outlined,
            ),
          ],
        ),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        entity: DatabaseEntity.imprint,
        metronId: details.id,
        metronUrl: details.resourceUrl,
        comicVineId: details.cvId,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}
