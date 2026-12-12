import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class PersonListTile extends ConsumerWidget {
  final int? characterId;
  final int? creatorId;
  final String name;
  final String? subtitle;
  final String? imageUrl;
  final VoidCallback? onTap;
  final bool isFirst;
  final bool isLast;
  final double horizontalPadding;

  const PersonListTile({
    super.key,
    this.characterId,
    this.creatorId,
    required this.name,
    this.subtitle,
    this.imageUrl,
    this.onTap,
    this.isFirst = false,
    this.isLast = false,
    this.horizontalPadding = 16,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCharacterId = characterId != null;
    final hasCreatorId = creatorId != null;
    final theme = Theme.of(context);

    final isFav = hasCharacterId
        ? ref.watch(isCharacterFavoriteProvider(characterId!)).asData?.value ??
              false
        : hasCreatorId
        ? ref.watch(isCreatorFavoriteProvider(creatorId!)).asData?.value ??
              false
        : false;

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

    var effectiveImageUrl = imageUrl;
    if ((effectiveImageUrl == null || effectiveImageUrl.trim().isEmpty)) {
      if (hasCharacterId && characterId! > 0) {
        effectiveImageUrl = ref
            .watch(characterImageStreamProvider(characterId!))
            .asData
            ?.value;
      } else if (hasCreatorId && creatorId! > 0) {
        effectiveImageUrl = ref
            .watch(creatorImageStreamProvider(creatorId!))
            .asData
            ?.value;
      }
    }

    final tag = hasCharacterId
        ? "character-image-$characterId"
        : hasCreatorId
        ? "creator-image-$creatorId"
        : null;

    return CoverHero(
      tag: tag,
      imageUrl: effectiveImageUrl,
      onTap: effectiveOnTap,
      circular: true,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        onTap: onTap,
        title: name,
        subtitle: subtitle,
        cover: hero(
          EntityCover(
            imageUrl: effectiveImageUrl,
            placeholderLabel: initials(name),
            width: 60,
            height: 60,
            borderRadius: 0,
            aspectRatio: 1,
            iconSize: 22,
            circular: true,
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
          ),
        ),
        trailing: isFav
            ? Icon(
                Icons.favorite,
                size: 20,
                semanticLabel: "Favorite",
                color: theme.colorScheme.primary,
              )
            : null,
      ),
    );
  }
}
