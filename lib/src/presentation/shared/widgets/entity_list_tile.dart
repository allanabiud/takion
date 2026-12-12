import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class EntityListTile extends ConsumerWidget {
  final String entityType;
  final int entityId;
  final String name;
  final String? subtitle;
  final String? imageUrl;
  final VoidCallback? onTap;
  final bool isFirst;
  final bool isLast;
  final double horizontalPadding;
  final double imageWidth;
  final double imageHeight;
  final double imageBorderRadius;
  final int? cacheWidth;
  final int? cacheHeight;
  final BoxFit fit;

  const EntityListTile({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.name,
    this.subtitle,
    this.imageUrl,
    this.onTap,
    this.isFirst = false,
    this.isLast = false,
    this.horizontalPadding = 16,
    this.imageWidth = 64,
    this.imageHeight = 64,
    this.imageBorderRadius = AppRadius.cover,
    this.cacheWidth,
    this.cacheHeight,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final multiplier = math.max(2.5, dpr);
    final effectiveCacheWidth =
        cacheWidth ??
        (imageWidth.isFinite
            ? (imageWidth * multiplier).round().clamp(80, 400)
            : 360);
    final effectiveCacheHeight = cacheHeight;

    var effectiveImageUrl = imageUrl;
    if ((effectiveImageUrl == null || effectiveImageUrl.trim().isEmpty) &&
        entityId > 0) {
      effectiveImageUrl = watchEntityImageUrl(ref, entityType, entityId);
    }

    return CoverHero(
      tag: entityId > 0 ? "$entityType-image-$entityId" : null,
      imageUrl: effectiveImageUrl,
      onTap: onTap,
      fit: fit,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        onTap: onTap,
        title: name,
        subtitle: subtitle,
        cover: hero(
          ColoredCover(
            borderRadius: imageBorderRadius,
            child: EntityCover(
              imageUrl: effectiveImageUrl,
              placeholderLabel: initials(name),
              width: imageWidth,
              height: imageHeight,
              borderRadius: 0,
              fit: fit,
              aspectRatio: imageWidth / imageHeight,
              iconSize: 20,
              cacheWidth: effectiveCacheWidth,
              cacheHeight: effectiveCacheHeight,
            ),
          ),
        ),
      ),
    );
  }
}

/// A tinted tile behind a logo or picture that may not fill it.
class ColoredCover extends StatelessWidget {
  const ColoredCover({
    super.key,
    required this.borderRadius,
    required this.child,
  });

  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: child,
      ),
    );
  }
}
