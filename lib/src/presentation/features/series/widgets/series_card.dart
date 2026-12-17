import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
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

  /// [CoverCard.widthOf] if null.
  final double? width;
  final bool? isRead;
  final ItemRole? role;

  /// A line under the name, such as how much of it is read.
  final Widget? footer;

  /// In place of the year, such as its place in a reading list.
  final String? label;

  const SeriesCard({
    super.key,
    required this.series,
    this.imageUrl,
    this.onTap,
    this.width,
    this.isRead,
    this.role,
    this.footer,
    this.label,
  });

  /// How tall a card this wide is under the longest of these names.
  static double heightFor(
    BuildContext context, {
    required Iterable<SeriesList> series,
    double? width,
    double footerHeight = 0,
  }) => CoverCard.heightFor(
    context,
    names: series.map(_nameOf),
    width: width ?? CoverCard.widthOf(context),
    footerHeight: footerHeight,
  );

  /// Without the year, which has its own line.
  static String _nameOf(SeriesList series) => series.yearBegan == null
      ? series.name
      : series.name.replaceFirst(RegExp(r"\s*\(\d{4}\)\s*$"), "");

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    return CoverHero(
      tag: series.id > 0 ? "series-${series.id}" : null,
      imageUrl: coverImage,
      onTap: onTap,
      builder: (context, hero, onTap) => CoverCard(
        width: width ?? CoverCard.widthOf(context),
        onTap: onTap,
        footer: footer,
        cover: hero(
          EntityCover(
            imageUrl: coverImage,
            placeholderLabel: initials(series.name),
            corners: CoverCard.corners,
            isFavorite: isFavorite,
            isRead: isRead ?? false,
            role: role,
            placeholderIcon: Icons.collections_bookmark_outlined,
            cacheWidth: 300,
          ),
        ),
        caption: CoverCaption(
          label: label ?? series.yearBegan?.toString(),
          name: _nameOf(series),
          status:
              label == null &&
                  series.yearBegan == null &&
                  !isSubscribed &&
                  isRead != true
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSubscribed)
                      SubscribedMark(size: CoverCaption.statusSize()),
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
      ),
    );
  }
}
