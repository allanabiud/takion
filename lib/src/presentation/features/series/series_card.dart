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

  /// How tall a card this wide is under the longest of these names.
  static double heightFor(
    BuildContext context, {
    required Iterable<SeriesList> series,
    double width = 120,
  }) =>
      width / (2 / 3) +
      _captionGap +
      CoverCaption.heightFor(context, names: series.map(_nameOf), width: width);

  static const double _captionGap = 6;

  /// Without the year, which has its own line.
  static String _nameOf(SeriesList series) => series.yearBegan == null
      ? series.name
      : series.name.replaceFirst(RegExp(r"\s*\(\d{4}\)\s*$"), "");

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
              const SizedBox(height: _captionGap),
              CoverCaption(
                label: series.yearBegan?.toString(),
                name: _nameOf(series),
                status:
                    series.yearBegan == null && !isSubscribed && isRead != true
                    ? null
                    : Row(
                        children: [
                          if (isSubscribed)
                            Icon(
                              Icons.notifications_active,
                              size: 18,
                              semanticLabel: "Subscribed",
                              color: theme.colorScheme.primary,
                            ),
                          StatusIndicatorIcons(
                            isPulled: false,
                            isCollected: false,
                            isRead: isRead ?? false,
                            isWishlisted: false,
                            size: CoverCaption.statusSize(),
                            alignEnd: true,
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
