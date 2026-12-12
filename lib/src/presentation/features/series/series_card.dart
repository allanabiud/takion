import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class SeriesCard extends ConsumerWidget {
  final SeriesList series;
  final String? imageUrl;
  final VoidCallback? onTap;
  final double width;
  final bool? isRead;
  final ItemRole? role;

  const SeriesCard({
    super.key,
    required this.series,
    this.imageUrl,
    this.onTap,
    this.width = 120,
    this.isRead,
    this.role,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isSubscribed = ref.watch(
      subscribedSeriesIdsSetProvider.select((set) => set.contains(series.id)),
    );
    final isFavorite = ref.watch(
      favoriteSeriesIdsSetProvider.select((set) => set.contains(series.id)),
    );

    final knownCover = [
      imageUrl,
      series.coverImage,
    ].where((url) => url != null && url.trim().isNotEmpty).firstOrNull;
    final coverImage =
        knownCover ??
        (series.id > 0
            ? ref.watch(seriesCoverImageProvider(series.id)).asData?.value
            : null);

    return SizedBox(
      width: width,
      child: CoverHero(
        tag: series.id > 0 ? "series-${series.id}" : null,
        imageUrl: coverImage,
        onTap: onTap,
        builder: (context, hero, onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.cover),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              hero(
                EntityCover(
                  imageUrl: coverImage,
                  placeholderLabel: initials(series.name),
                  isFavorite: isFavorite,
                  isRead: isRead ?? false,
                  role: role,
                  placeholderIcon: Icons.collections_bookmark_outlined,
                  cacheWidth: 300,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                series.name,
                style: theme.textTheme.bodySmall?.copyWith(
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 20,
                child: Row(
                  children: [
                    if (isSubscribed)
                      Icon(
                        Icons.notifications_active,
                        size: 16,
                        semanticLabel: "Subscribed",
                        color: theme.colorScheme.primary,
                      ),
                    if (isSubscribed && isRead == true)
                      const SizedBox(width: 6),
                    StatusIndicatorIcons(
                      isPulled: false,
                      isCollected: false,
                      isRead: isRead ?? false,
                      isWishlisted: false,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
