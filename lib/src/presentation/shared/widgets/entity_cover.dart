import "package:cached_network_image/cached_network_image.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/image_retry.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/image_error_placeholder.dart";

class EntityCover extends StatelessWidget {
  final String? imageUrl;
  final String? placeholderLabel;
  final bool isFavorite;
  final bool isRead;
  final ItemRole? role;
  final String? syncStatus;
  final double borderRadius;

  /// In place of [borderRadius], for a cover that fills one side of a card.
  final BorderRadius? corners;
  final double aspectRatio;
  final double? width;
  final double? height;
  final IconData placeholderIcon;
  final double iconSize;
  final int? cacheWidth;
  final int? cacheHeight;
  final Alignment alignment;
  final Widget? overlay;
  final Duration fadeInDuration;
  final Duration fadeOutDuration;
  final bool circular;
  final Widget Function(BuildContext context, String url, Object error)?
  errorBuilder;
  final PlaceholderWidgetBuilder? placeholder;

  final BoxFit fit;

  const EntityCover({
    super.key,
    this.imageUrl,
    this.placeholderLabel,
    this.isFavorite = false,
    this.isRead = false,
    this.role,
    this.syncStatus,
    this.borderRadius = AppRadius.cover,
    this.corners,
    this.aspectRatio = 2 / 3,
    this.width,
    this.height,
    this.placeholderIcon = Icons.image,
    this.iconSize = 24,
    this.cacheWidth,
    this.cacheHeight,
    this.alignment = Alignment.center,
    this.overlay,
    this.fadeInDuration = const Duration(milliseconds: 200),
    this.fadeOutDuration = const Duration(milliseconds: 200),
    this.circular = false,
    this.errorBuilder,
    this.placeholder,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasFailedSync = syncStatus == "failed";
    final hasConflictSync = syncStatus == "conflict";
    final hasRoleBadge = role != null && role != ItemRole.standard;

    final corners = circular
        ? BorderRadius.zero
        : this.corners ?? BorderRadius.circular(borderRadius);

    Widget cover = RepaintBoundary(
      child: ClipRRect(
        borderRadius: corners,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              imageUrl != null && imageUrl!.isNotEmpty
                  ? ImageRetry(
                      url: imageUrl!,
                      builder: (context, attempt, onFailed) =>
                          CachedNetworkImage(
                            key: ValueKey(attempt),
                            imageUrl: imageUrl!,
                            fit: fit,
                            alignment: alignment,
                            memCacheWidth: cacheWidth,
                            memCacheHeight: cacheHeight,
                            fadeInDuration: fadeInDuration,
                            fadeOutDuration: fadeOutDuration,
                            placeholder:
                                placeholder ??
                                (context, url) => Container(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                ),
                            errorWidget: (context, url, error) {
                              onFailed();
                              return errorBuilder?.call(context, url, error) ??
                                  imageErrorPlaceholder(
                                    context,
                                    url,
                                    error,
                                    label: placeholderLabel,
                                    icon: placeholderIcon,
                                    iconSize: iconSize,
                                  );
                            },
                          ),
                    )
                  : Container(
                      color:
                          placeholderLabel != null &&
                              placeholderLabel!.isNotEmpty
                          ? theme.colorScheme.secondaryContainer
                          : theme.colorScheme.surfaceContainerHighest,
                      child:
                          placeholderLabel != null &&
                              placeholderLabel!.isNotEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    placeholderLabel!,
                                    style: TextStyle(
                                      color: theme
                                          .colorScheme
                                          .onSecondaryContainer,
                                      fontSize: iconSize,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            )
                          : Icon(placeholderIcon, size: iconSize),
                    ),
              if (hasRoleBadge || hasFailedSync || hasConflictSync)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasRoleBadge) RoleBadge(role: role!),
                      if (hasRoleBadge && (hasFailedSync || hasConflictSync))
                        const SizedBox(height: 3),
                      if (hasFailedSync)
                        _CoverBadge(
                          message: "Not sent yet, will try again",
                          icon: Icons.sync_problem_outlined,
                          fill: theme.colorScheme.errorContainer,
                          color: theme.colorScheme.onErrorContainer,
                        )
                      else if (hasConflictSync)
                        _CoverBadge(
                          message: "Changed here and on Metron",
                          icon: Icons.warning_amber_rounded,
                          fill: theme.colorScheme.tertiaryContainer,
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                    ],
                  ),
                ),
              if (isFavorite)
                Positioned(
                  top: 4,
                  right: 4,
                  child: _CoverBadge(
                    message: "Favorite",
                    icon: Icons.favorite,
                    fill: theme.colorScheme.primaryContainer,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: corners,
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.25,
                      ),
                      width: 0.5,
                    ),
                  ),
                ),
              ),
              ?overlay,
            ],
          ),
        ),
      ),
    );

    if (circular) {
      cover = ClipOval(
        child: SizedBox(width: width, height: height, child: cover),
      );
    } else if (width != null || height != null) {
      cover = SizedBox(width: width, height: height, child: cover);
    }

    return cover;
  }
}

class _CoverBadge extends StatelessWidget {
  const _CoverBadge({
    required this.message,
    required this.icon,
    required this.fill,
    required this.color,
  });

  final String message;
  final IconData icon;
  final Color fill;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppRadius.inner),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Icon(icon, size: 13, color: color),
      ),
    );
  }
}
