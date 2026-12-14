import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/shared/widgets/cover_hero.dart";
import "package:takion/src/presentation/shared/widgets/smart_entity_image.dart";
import "package:takion/src/presentation/shared/widgets/text_block.dart";

class PersonCard extends ConsumerWidget {
  const PersonCard({
    super.key,
    this.characterId,
    this.creatorId,
    required this.name,
    this.subtitle,
    this.imageUrl,
    this.onTap,
    this.width,
    this.isFavorite = false,
  });

  final int? characterId;
  final int? creatorId;
  final String name;
  final String? subtitle;
  final String? imageUrl;
  final VoidCallback? onTap;
  final double? width;
  final bool isFavorite;

  /// How tall the tallest card with these names is.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> names,
    Iterable<String> subtitles = const [],
    required double width,
  }) {
    final style = Theme.of(context).textTheme.bodySmall;
    final subtitle = textBlockHeight(
      context,
      subtitles,
      style: style,
      width: width - 8,
      maxLines: 1,
    );
    return 4 +
        80 +
        6 +
        (subtitle == 0 ? 0 : subtitle + 2) +
        textBlockHeight(
          context,
          names,
          style: style?.copyWith(fontWeight: FontWeight.w600),
          width: width - 8,
          maxLines: 2,
        ) +
        4;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;

    final hasCharacterId = characterId != null;
    final hasCreatorId = creatorId != null;
    final entityType = hasCharacterId
        ? "character"
        : (hasCreatorId ? "creator" : null);
    final entityId = characterId ?? creatorId;

    final isFav =
        isFavorite ||
        (hasCharacterId
            ? ref
                      .watch(isCharacterFavoriteProvider(characterId!))
                      .asData
                      ?.value ??
                  false
            : hasCreatorId
            ? ref.watch(isCreatorFavoriteProvider(creatorId!)).asData?.value ??
                  false
            : false);

    final effectiveOnTap =
        onTap ??
        (hasCharacterId
            ? () => context.pushRoute(
                CharacterDetailsRoute(characterId: characterId!),
              )
            : hasCreatorId
            ? () =>
                  context.pushRoute(CreatorDetailsRoute(creatorId: creatorId!))
            : null);

    Widget card = CoverHero(
      tag: entityId == null ? null : "$entityType-image-$entityId",
      imageUrl: imageUrl,
      circular: true,
      onTap: effectiveOnTap,
      builder: (context, hero, onTap) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.cover),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Stack(
                children: [
                  hero(
                    SmartEntityImage(
                      entityType: entityType,
                      entityId: entityId,
                      name: name,
                      imageUrl: imageUrl,
                      width: 80,
                      height: 80,
                      isCircle: true,
                    ),
                  ),
                  if (isFav)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.colorScheme.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.favorite,
                          size: 13,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              const VGap(6),
              if (hasSubtitle) ...[
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 2),
              ],
              Text(
                name,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );

    if (width != null) {
      card = SizedBox(width: width, child: card);
    }

    return card;
  }
}
