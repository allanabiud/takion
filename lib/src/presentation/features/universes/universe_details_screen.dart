import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/universes/providers/universe_details_provider.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class UniverseDetailsScreen extends ConsumerStatefulWidget {
  const UniverseDetailsScreen({
    super.key,
    @pathParam required this.universeId,
    this.initialImageUrl,
  });

  final int universeId;
  final String? initialImageUrl;

  @override
  ConsumerState<UniverseDetailsScreen> createState() =>
      _UniverseDetailsScreenState();
}

class _UniverseDetailsScreenState extends ConsumerState<UniverseDetailsScreen>
    with
        ResourceUrlActions<UniverseDetails>,
        DetailRefreshActions<UniverseDetails> {
  @override
  String? resourceUrlOf(UniverseDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "universe";

  @override
  String shareSubjectOf(UniverseDetails details) => details.name;

  @override
  String get entityLabel => "Universe";

  @override
  Future<UniverseDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getUniverseDetails(widget.universeId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(universeDetailsProvider(widget.universeId));
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(universeDetailsProvider(widget.universeId));

    return DetailScreenShell<UniverseDetails>(
      asyncValue: detailsAsync,
      entityId: widget.universeId,
      entityType: "universe",
      loadingImageUrl: widget.initialImageUrl,
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "universe-image-${d.id}",
      toTitle: (d) => d.name,
      toMeta: (d) => [
        if (d.designation?.trim() case final designation?
            when designation.isNotEmpty)
          DetailMetaText(designation),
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
      sheetContentBuilder: (context, d, ref) =>
          _buildUniverseSheetSlivers(d, context, ref),
    );
  }

  Iterable<Widget> _buildUniverseSheetSlivers(
    UniverseDetails details,
    BuildContext context,
    WidgetRef ref,
  ) sync* {
    if (details.desc?.trim() case final description?
        when description.isNotEmpty) {
      yield DetailSection(
        child: ExpandableDescription(description: description),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        entity: DatabaseEntity.universe,
        metronId: details.id,
        metronUrl: details.resourceUrl,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}
