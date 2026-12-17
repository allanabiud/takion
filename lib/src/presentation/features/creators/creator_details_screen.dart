import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/creators/providers/creator_details_provider.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/detail_refresh_actions.dart";
import "package:takion/src/presentation/shared/favorite_toggle_actions.dart";
import "package:takion/src/presentation/shared/resource_url_actions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class CreatorDetailsScreen extends ConsumerStatefulWidget {
  const CreatorDetailsScreen({
    super.key,
    @pathParam required this.creatorId,
    this.initialImageUrl,
  });

  final int creatorId;
  final String? initialImageUrl;

  @override
  ConsumerState<CreatorDetailsScreen> createState() =>
      _CreatorDetailsScreenState();
}

class _CreatorDetailsScreenState extends ConsumerState<CreatorDetailsScreen>
    with
        ResourceUrlActions<CreatorDetails>,
        FavoriteToggleActions,
        DetailRefreshActions<CreatorDetails> {
  @override
  String? resourceUrlOf(CreatorDetails details) => details.resourceUrl;

  @override
  String get resourceLabel => "creator";

  @override
  String shareSubjectOf(CreatorDetails details) => details.name;

  @override
  String get entityLabel => "Creator";

  @override
  Future<CreatorDetails> fetchDetails() {
    return ref
        .read(catalogRepositoryProvider)
        .getCreatorDetails(widget.creatorId, forceRefresh: true);
  }

  @override
  void invalidateDetails() {
    ref.invalidate(creatorDetailsProvider(widget.creatorId));
  }

  Future<void> _toggleFavorite() {
    return toggleFavoriteWithUndo(
      context,
      isFavorite: ref.read(isCreatorFavoriteProvider(widget.creatorId).future),
      toggle: () async {
        final repository = ref.read(favoritesRepositoryProvider);
        await repository.toggleCreatorFavorite(widget.creatorId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(creatorDetailsProvider(widget.creatorId));
    final isFavoriteAsync = ref.watch(
      isCreatorFavoriteProvider(widget.creatorId),
    );
    final isFavorite = isFavoriteAsync.asData?.value ?? false;

    return DetailScreenShell<CreatorDetails>(
      asyncValue: detailsAsync,
      entityId: widget.creatorId,
      loadingImageUrl: widget.initialImageUrl,
      entityType: "creator",
      toImageUrl: (d) => d.image,
      toHeroTag: (d) => "creator-image-${d.id}",
      toTitle: (d) => d.name,
      toMeta: (d) => [
        if (d.alias.isNotEmpty) DetailMetaText(d.alias.join(", ")),
      ],
      onRefresh: (_) => refreshDetails(context),
      onRetry: () => refreshDetails(context),
      onShare: (d) => shareResourceUrl(context, d),
      onOpenInBrowser: (d) => openResourceUrlInBrowser(context, d),
      circular: true,
      heroWidth: 220,
      heroHeight: 220,
      toFavorite: (d) => FavoriteToggleButton(
        isFavorite: isFavorite,
        onToggleFavorite: _toggleFavorite,
      ),
      sheetContentBuilder: (context, data, ref) => _buildSections(data),
    );
  }

  Iterable<Widget> _buildSections(CreatorDetails details) sync* {
    if (details.desc?.trim() case final description?
        when description.isNotEmpty) {
      yield DetailSection(
        child: ExpandableDescription(description: description),
      );
    }
    if (details.birth != null || details.death != null) {
      yield DetailSection(
        child: DetailsPropertyCard(
          items: [
            if (details.birth case final birth?)
              DetailPropertyItem(
                label: "Born",
                icon: Icons.cake_outlined,
                value: DateFormatter.comicDate(birth),
              ),
            if (details.death case final death?)
              DetailPropertyItem(
                label: "Died",
                icon: Icons.calendar_today_outlined,
                value: DateFormatter.comicDate(death),
              ),
          ],
        ),
      );
    }
    yield DetailSection(
      child: DatabaseIdsSection(
        entity: DatabaseEntity.creator,
        metronId: details.id,
        metronUrl: details.resourceUrl,
        comicVineId: details.cvId,
        gcdId: details.gcdId,
        modifiedAt: details.modified,
      ),
    );
  }
}
