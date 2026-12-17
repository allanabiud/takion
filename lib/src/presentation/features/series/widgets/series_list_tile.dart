import "dart:math" as math;

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/series_format.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// How many of the user's own comics of a series a page is about. The comics
/// of the series that are not in the library do not count.
class SeriesTally {
  /// Read ones, out of those in the library.
  SeriesTally.read(({int count, int library}) counts)
    : this._(counts.count, counts.library, counts.count);

  /// Ones left to read. The bright spines are those that have been read.
  SeriesTally.unread(({int count, int library}) counts)
    : this._(
        counts.count,
        counts.library,
        counts.library - counts.count,
        "unread",
      );

  /// Ones left to rate, out of those that have been read.
  SeriesTally.unrated(({int count, int library}) counts)
    : this._(
        counts.count,
        counts.library,
        counts.library - counts.count,
        "unrated",
      );

  const SeriesTally._(this.count, this.total, this.done, [this.unit]);

  final int count;
  final int total;
  final int done;
  final String? unit;
}

class SeriesListTile extends ConsumerWidget {
  final SeriesList series;
  final VoidCallback? onTap;
  final bool isFirst;
  final bool isLast;
  final bool? isRead;
  final double horizontalPadding;
  final ItemRole? role;

  /// Shown in place of how much of the whole series is read or owned.
  final SeriesTally? tally;

  /// Whether the number beside the spines is how many are owned, however many
  /// have been read.
  final bool countsOwned;

  /// How many of its comics are on the wishlist.
  final int? wishlistCount;
  final String? syncStatus;
  final bool selected;
  final Widget? trailing;

  const SeriesListTile({
    super.key,
    required this.series,
    this.onTap,
    this.isFirst = false,
    this.isLast = false,
    this.isRead,
    this.horizontalPadding = 16,
    this.role,
    this.tally,
    this.countsOwned = false,
    this.wishlistCount,
    this.syncStatus,
    this.selected = false,
    this.trailing,
  });

  /// Formats such as TPB are in the name already.
  String _typeToShow(String? type) => switch (type?.toLowerCase()) {
    null || "single issue" || "limited series" => "",
    _ => seriesFormat(type) == null ? type! : "",
  };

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

    final type = _typeToShow(series.seriesType);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = selected ? colors.onPrimaryContainer : colors.onSurfaceVariant;

    return CoverHero(
      tag: "series-${series.id}",
      imageUrl: coverImage,
      onTap: effectiveOnTap,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        selected: selected,
        trailing: trailing,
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
        footer: seriesProgressLine(
          ref,
          series: series,
          tally: tally,
          countsOwned: countsOwned,
          style: theme.textTheme.bodyMedium?.copyWith(color: ink),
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
                        "${effectiveYear ?? ""}",
                        style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                      ),
                      if (type.isNotEmpty)
                        Text(
                          type,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                    ],
                  ),
                ),
                if (wishlistCount case final count?)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.turned_in_not,
                        semanticLabel: "On your wishlist",
                        size: 18,
                        color: colors.primary,
                      ),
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

/// How much of a series is read, as spines and a count, or the status of its
/// only comic. Null while there is nothing to show.
Widget? seriesProgressLine(
  WidgetRef ref, {
  required SeriesList series,
  SeriesTally? tally,
  bool countsOwned = false,
  TextStyle? style,
}) {
  int? ifPositive(int? value) => value != null && value > 0 ? value : null;
  // Asks Metron when it is not stored, which a tally has no need for.
  final total =
      ifPositive(series.issueCount) ??
      (tally != null
          ? null
          : ref.watch(cachedSeriesIssueCountProvider(series.id)).asData?.value);
  final progress = ref.watch(
    seriesProgressProvider.select((all) => all.value?[series.id]),
  );
  final owned = progress?.owned ?? 0;
  final unread = progress?.unread ?? 0;
  // The bright spines are part of the number beside them.
  final read = countsOwned ? owned - unread : progress?.read ?? 0;
  final count = read + unread;
  return (tally?.total ?? math.max(total ?? 0, count)) == 1 && count > 0
      ? SingleComicStatus(
          // Unrated ones have been read, and others may be owned.
          isRead: tally?.unit == "unrated" || (progress?.read ?? 0) > 0,
          isOwned: tally?.unit != "unrated" && owned > 0,
          label: tally?.unit == null ? null : "${tally!.count} ${tally.unit}",
        )
      : tally != null
      ? SpinesWithCount(
          total: tally.total,
          read: tally.done,
          owned: tally.total,
          count: tally.count,
          unit: tally.unit,
        )
      : count > 0
      ? SpinesWithCount(
          // New series can have more comics than Metron said before.
          total: math.max(total ?? 0, count),
          read: read,
          owned: count,
          count: count,
          // Until Metron's total is known.
          unit: total != null
              ? null
              : owned == count
              ? "owned"
              : read == count
              ? "read"
              : "in library",
        )
      : total == null
      ? null
      : Text(total == 1 ? "1 issue" : "$total issues", style: style);
}
