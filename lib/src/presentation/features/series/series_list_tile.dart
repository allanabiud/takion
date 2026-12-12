import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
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
  final int? categoryCount;
  final String? categoryLabel;
  final bool showProgressBar;
  final int? ownedCount;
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
    this.categoryLabel,
    this.showProgressBar = false,
    this.ownedCount,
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
    final colors = Theme.of(context).colorScheme;
    final total = totalIssuesCount ?? "…";
    final issues = totalIssuesCount == 1 ? "issue" : "issues";
    final hasProgress =
        showProgressBar && totalIssuesCount != null && totalIssuesCount > 0;

    return CoverHero(
      tag: "series-${series.id}",
      imageUrl: coverImage,
      onTap: effectiveOnTap,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        alignTop: true,
        onTap: onTap,
        cover: hero(
          EntityCover(
            imageUrl: coverImage,
            placeholderLabel: initials(series.name),
            isFavorite: isFavorite,
            role: role,
            syncStatus: syncStatus,
            placeholderIcon: Icons.collections_bookmark_outlined,
            width: 60,
            height: 90,
            aspectRatio: 60 / 90,
            borderRadius: AppRadius.smallCover,
            cacheWidth: 180,
          ),
        ),
        title: type.isNotEmpty ? "${series.name} ($type)" : series.name,
        children: [
          const SizedBox(height: 4),
          // The year and the count can wrap, but neither is split.
          Wrap(
            spacing: 12,
            children: [
              for (final text in [
                if (effectiveYear != null) "$effectiveYear" else "…",
                if (categoryCount != null)
                  "$categoryCount of $total $issues"
                else
                  "$total $issues",
              ])
                Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (hasProgress)
            _SeriesProgress(
              seriesId: series.id,
              total: totalIssuesCount,
              count: categoryCount ?? ownedCount,
            ),
          if (isSubscribed || isRead == true) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (isSubscribed) const _SubscribedChip(),
                if (isRead == true)
                  const StatusIndicatorIcons(
                    isPulled: false,
                    isCollected: false,
                    isRead: true,
                    isWishlisted: false,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SubscribedChip extends StatelessWidget {
  const _SubscribedChip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.inner),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(Icons.notifications_active, size: 14, color: color),
          Text(
            "Subscribed",
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _SeriesProgress extends ConsumerWidget {
  const _SeriesProgress({
    required this.seriesId,
    required this.total,
    required this.count,
  });

  final int seriesId;
  final int total;

  /// How many of the issues the list is about. Counts the owned ones if null.
  final int? count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done =
        count ?? ref.watch(seriesOwnedCountProvider(seriesId)).value ?? 0;
    if (done <= 0) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: WavyProgress(value: done / total),
    );
  }
}
