import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A subscribed series: its newest cover, and when the next issue is out.
class SeriesSubscriptionCard extends ConsumerWidget {
  const SeriesSubscriptionCard({
    super.key,
    required this.series,
    this.isEnded = false,
    this.onTap,
  });

  final SeriesList series;

  /// Shows the years it ran instead of only the first.
  final bool isEnded;
  final VoidCallback? onTap;

  String? get _years {
    final (began, end) = (series.yearBegan, series.yearEnd);
    return isEnded && began != null && end != null && end > began
        ? "$began\u2013$end"
        : began?.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final card = ref.watch(subscriptionSeriesCardProvider(series.id)).value;
    final nextDate = card?.nextIssueDate;
    final name = (card?.seriesName?.trim().isNotEmpty ?? false)
        ? card!.seriesName!
        : series.name;
    final cover = [
      card?.mostRecentIssueImage,
      series.coverImage,
    ].where((url) => url != null && url.trim().isNotEmpty).firstOrNull;

    return CoverHero(
      tag: "series-${series.id}",
      imageUrl: cover,
      onTap:
          onTap ??
          () => context.pushRoute(SeriesDetailsRoute(seriesId: series.id)),
      builder: (context, hero, onTap) => CoverCard(
        width: double.infinity,
        onTap: onTap,
        cover: hero(
          EntityCover(
            imageUrl: cover,
            placeholderLabel: initials(name),
            corners: CoverCard.corners,
            syncStatus: ref
                .watch(seriesSubscriptionProvider(series.id))
                .value
                ?.syncStatus,
            cacheWidth: 400,
          ),
        ),
        caption: CoverCaption(
          label: nextDate == null ? _years : DateFormat.MMMd().format(nextDate),
          name: name,
          status: nextDate == null
              ? null
              : Icon(
                  Icons.event_outlined,
                  semanticLabel: "Next issue",
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
        ),
      ),
    );
  }
}
