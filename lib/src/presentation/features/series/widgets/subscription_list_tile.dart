import "package:auto_route/auto_route.dart";
import "package:clock/clock.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A subscribed series with its next comic, or the newest one when nothing is
/// announced.
class SubscriptionListTile extends ConsumerWidget {
  const SubscriptionListTile({
    super.key,
    required this.subscription,
    required this.isFirst,
    required this.isLast,
  });

  final SubscribedSeries subscription;
  final bool isFirst;
  final bool isLast;

  String get _years {
    final series = subscription.series;
    final (began, end) = (series.yearBegan, series.yearEnd);
    return subscription.isEnded && began != null && end != null && end > began
        ? "$began\u2013$end"
        : began?.toString() ?? "";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = subscription.series;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quietText = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final cover =
        series.coverImage ??
        ref.watch(seriesCoverImageProvider(series.id)).value;
    final isFavorite = ref.watch(
      favoriteSeriesIdsSetProvider.select((ids) => ids.contains(series.id)),
    );
    final next = subscription.nextIssue;
    final issue = next ?? subscription.latestIssue;

    return CoverHero(
      tag: "series-${series.id}",
      imageUrl: cover,
      onTap: () => context.pushRoute(
        SeriesDetailsRoute(seriesId: series.id, initialImageUrl: cover),
      ),
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        onTap: onTap,
        coverWidth: CoverRow.comicWidthOf(context),
        cover: hero(
          EntityCover(
            imageUrl: cover,
            placeholderLabel: initials(series.name),
            isFavorite: isFavorite,
            syncStatus: subscription.syncStatus,
            corners: CoverRow.comicCorners,
            cacheWidth: 240,
          ),
        ),
        title: series.name,
        titleMaxLines: 2,
        footer: issue == null
            ? Text("No date yet", style: quietText)
            : Semantics(
                label: next == null ? "Newest comic" : "Next comic",
                child: Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      "#${issue.number}",
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: next == null
                            ? colors.onSurfaceVariant
                            : colors.primary,
                      ),
                    ),
                    Text(
                      next == null
                          ? "Out since ${DateFormatter.comicDate(issue.date)}"
                          : _upcomingDate(issue.date),
                      style: quietText,
                    ),
                  ],
                ),
              ),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(_years, style: quietText),
                  if (next != null) _Countdown(date: next.date),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _upcomingDate(DateTime date) => date.year == clock.now().year
      ? DateFormat.MMMEd().format(date)
      : DateFormatter.comicDate(date);
}

/// How long until a comic is out. It stands out in the last week.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final now = clock.now();
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    final isSoon = days < 7;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: isSoon ? colors.primaryContainer : colors.surfaceContainerHigh,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          switch (days) {
            <= 0 => "Today",
            1 => "Tomorrow",
            < 14 => "$days days",
            < 60 => "${days ~/ 7} weeks",
            _ => "${days ~/ 30} months",
          },
          style: theme.textTheme.labelLarge?.copyWith(
            color: isSoon ? colors.onPrimaryContainer : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
