import "dart:math" as math;

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class SeriesListTile extends ConsumerWidget {
  final SeriesList series;
  final VoidCallback? onTap;
  final bool isFirst;
  final bool isLast;
  final bool? isRead;
  final double horizontalPadding;
  final ItemRole? role;

  /// How many of its issues the list is about, such as the unread ones.
  final int? categoryCount;

  /// What [categoryCount] counts, where that is not what the spines show.
  final IconData? categoryIcon;

  /// Whether the number beside the spines is how many have been read, however
  /// many are owned.
  final bool countsRead;
  final String? syncStatus;

  const SeriesListTile({
    super.key,
    required this.series,
    this.onTap,
    this.isFirst = false,
    this.isLast = false,
    this.isRead,
    this.horizontalPadding = 16,
    this.role,
    this.categoryCount,
    this.categoryIcon,
    this.countsRead = false,
    this.syncStatus,
  });

  String _formatSeriesType(String? type) {
    if (type == null) return "";
    final lower = type.toLowerCase();
    if (lower == "single issue") {
      return "";
    }
    if (lower == "limited series") {
      return "";
    }
    if (lower.contains("trade paperback") || lower.contains("tpb")) {
      return "TPB";
    }
    if (lower.contains("hardcover") || lower.contains("hc")) {
      return "HC";
    }
    if (lower.contains("graphic novel") || lower.contains("gn")) {
      return "GN";
    }
    if (lower.contains("omnibus")) {
      return "Omnibus";
    }
    return type;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSubscribed = ref.watch(
      subscribedSeriesIdsSetProvider.select((set) => set.contains(series.id)),
    );
    final isFavorite = ref.watch(
      favoriteSeriesIdsSetProvider.select((set) => set.contains(series.id)),
    );
    int? ifPositive(int? value) => value != null && value > 0 ? value : null;

    // Each watch below is a live query per row, so only fill in what is
    // missing from the list itself.
    final effectiveYear =
        ifPositive(series.yearBegan) ??
        ifPositive(
          ref.watch(seriesStreamProvider(series.id)).asData?.value?.yearBegan,
        );
    final totalIssuesCount =
        ifPositive(series.issueCount) ??
        ref.watch(cachedSeriesIssueCountProvider(series.id)).asData?.value;
    final knownCover = series.coverImage;
    final coverImage = knownCover != null && knownCover.trim().isNotEmpty
        ? knownCover
        : ref.watch(seriesCoverImageProvider(series.id)).asData?.value;
    final effectiveOnTap =
        onTap ??
        () {
          context.pushRoute(
            SeriesDetailsRoute(
              seriesId: series.id,
              initialImageUrl: coverImage,
            ),
          );
        };

    final type = _formatSeriesType(series.seriesType);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final progress = ref.watch(
      seriesProgressProvider.select((all) => all.value?[series.id]),
    );
    final read = progress?.read ?? 0;
    final owned = progress?.owned ?? 0;
    final total = totalIssuesCount;
    final hasProgress = total != null && (read > 0 || owned > 0);

    return CoverHero(
      tag: "series-${series.id}",
      imageUrl: coverImage,
      onTap: effectiveOnTap,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        onTap: onTap,
        coverWidth: CoverRow.comicWidthOf(context),
        cover: hero(
          EntityCover(
            imageUrl: coverImage,
            placeholderLabel: initials(series.name),
            isFavorite: isFavorite,
            role: role,
            syncStatus: syncStatus,
            placeholderIcon: Icons.collections_bookmark_outlined,
            corners: CoverRow.comicCorners,
            cacheWidth: 240,
          ),
        ),
        title: series.name,
        titleMaxLines: 2,
        footer: hasProgress
            ? SpinesWithCount(
                total: total,
                read: read,
                owned: owned,
                count: countsRead
                    ? read
                    : categoryIcon == null
                    ? categoryCount ?? math.max(read, owned)
                    : math.max(read, owned),
              )
            : total == null
            ? null
            : Text(
                total == 1 ? "1 issue" : "$total issues",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        effectiveYear == null ? "…" : "$effectiveYear",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (type.isNotEmpty)
                        Text(
                          type,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if ((categoryIcon, categoryCount) case (
                  final icon?,
                  final count?,
                ))
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Icon(icon, size: 18, color: colors.primary),
                      Text(
                        "$count",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                if (isSubscribed) const SubscribedMark(),
                if (isRead == true)
                  const StatusIndicatorIcons(
                    isPulled: false,
                    isCollected: false,
                    isRead: true,
                    isWishlisted: false,
                    alignEnd: true,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
