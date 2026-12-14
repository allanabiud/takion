import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class TopEntityTile extends ConsumerWidget {
  final int index;
  final EntityStat entity;
  final bool isCharacter;
  final bool isLast;

  const TopEntityTile({
    super.key,
    required this.index,
    required this.entity,
    required this.isCharacter,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final cachedImage = isCharacter
        ? ref.watch(characterImageStreamProvider(entity.id)).asData?.value
        : ref.watch(creatorImageStreamProvider(entity.id)).asData?.value;

    return CoverRow(
      isFirst: index == 0,
      isLast: isLast,
      onTap: () => context.pushRoute(
        isCharacter
            ? CharacterDetailsRoute(characterId: entity.id)
            : CreatorDetailsRoute(creatorId: entity.id),
      ),
      cover: EntityCover(
        imageUrl: cachedImage,
        placeholderLabel: initials(entity.name),
        width: 48,
        height: 48,
        aspectRatio: 1,
        iconSize: 16,
        circular: true,
        alignment: Alignment.topCenter,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
      ),
      title: entity.name,
      trailing: SpacedPadding(
        padding: const EdgeInsets.only(right: 6),
        child: AnimatedCounterText(
          value: entity.count,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
