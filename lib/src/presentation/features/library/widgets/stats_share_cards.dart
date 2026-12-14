import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:intl/intl.dart" hide TextDirection;
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// One picture of stats to share, as tall as a phone's screen.
class StatsShareCard {
  const StatsShareCard({
    required this.id,
    required this.label,
    required this.child,
  });

  /// The size it is laid out in. Pictures are three times as large.
  static const Size size = Size(360, 640);

  final String id;

  /// What it is about, below its preview.
  final String label;
  final Widget child;
}

/// The pictures there is something to show on.
List<StatsShareCard> buildStatsShareCards({
  required LibraryFilter filter,
  required ReadingPeriodStats reading,
  required CollectionPeriodStats collection,
  required CollectionStats? totals,
  required DateTime now,
}) {
  final period = sharePeriodLabel(filter, now);
  final covers = [
    for (final read in reading.recent)
      (url: read.imageUrl, label: coverLabel(_titleOf(read))),
  ];
  Widget ranking(String title, _Ink ink, List<RankedEntity> entities) =>
      _RankingCard(period: period, title: title, ink: ink, entities: entities);

  return [
    if (reading.reads > 0) ...[
      StatsShareCard(
        id: "summary",
        label: "Summary",
        child: _SummaryCard(period: period, stats: reading, covers: covers),
      ),
      StatsShareCard(
        id: "read",
        label: "Comics read",
        child: _TrendCard(
          period: period,
          ink: _Ink.bold,
          total: reading.reads,
          label: reading.reads == 1 ? "comic read" : "comics read",
          trend: buildTrend(reading.readsPerDay, filter, now),
          note: _busiest(reading.readsPerDay),
        ),
      ),
    ],
    if (covers.length >= 3)
      StatsShareCard(
        id: "covers",
        label: "Covers",
        child: _CoversCard(period: period, covers: covers),
      ),
    if (reading.rankings.series.isNotEmpty)
      StatsShareCard(
        id: "series",
        label: "Top series",
        child: _TopSeriesCard(period: period, series: reading.rankings.series),
      ),
    if (reading.bestStreak > 1)
      StatsShareCard(
        id: "streak",
        label: "Streak",
        child: _StreakCard(period: period, stats: reading),
      ),
    if (reading.averageRating case final average?)
      StatsShareCard(
        id: "ratings",
        label: "Ratings",
        child: _RatingsCard(
          period: period,
          average: average,
          ratings: reading.ratings,
        ),
      ),
    if (reading.rankings.characters.isNotEmpty)
      StatsShareCard(
        id: "characters",
        label: "Characters",
        child: ranking(
          "My top characters",
          _Ink.calm,
          reading.rankings.characters,
        ),
      ),
    if (reading.rankings.creators.isNotEmpty)
      StatsShareCard(
        id: "creators",
        label: "Creators",
        child: ranking("My top creators", _Ink.bold, reading.rankings.creators),
      ),
    if (reading.rankings.publishers.isNotEmpty)
      StatsShareCard(
        id: "publishers",
        label: "Publishers",
        child: ranking(
          "My top publishers",
          _Ink.dark,
          reading.rankings.publishers,
        ),
      ),
    if (collection.added > 0)
      StatsShareCard(
        id: "added",
        label: "Comics added",
        child: _TrendCard(
          period: period,
          ink: _Ink.warm,
          total: collection.added,
          label: collection.added == 1 ? "comic added" : "comics added",
          trend: buildTrend(collection.addedPerDay, filter, now),
          note: switch (collection.newSeries) {
            0 => null,
            1 => "1 new series",
            final count => "$count new series",
          },
        ),
      ),
    if (totals != null && totals.totalItems > 0) ...[
      StatsShareCard(
        id: "library",
        label: "My library",
        child: _LibraryCard(totals: totals),
      ),
      StatsShareCard(
        id: "value",
        label: "Value",
        child: _ValueCard(totals: totals),
      ),
    ],
  ];
}

String sharePeriodLabel(LibraryFilter filter, DateTime now) {
  switch (filter) {
    case LibraryFilter.week:
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      final sunday = DateTime(monday.year, monday.month, monday.day + 6);
      return monday.month == sunday.month
          ? "${DateFormat.MMMM().format(monday)} ${monday.day}–${sunday.day}"
          : "${DateFormat.MMMd().format(monday)} – "
                "${DateFormat.MMMd().format(sunday)}";
    case LibraryFilter.month:
      return DateFormat.yMMMM().format(now);
    case LibraryFilter.year:
      return "${now.year}";
    case LibraryFilter.allTime:
      return "All time";
  }
}

String _titleOf(RecentRead read) => "${read.seriesName} #${read.issueNumber}";

/// The day with the most comics, once there is one that stands out.
String? _busiest(Map<DateTime, int> perDay) {
  if (perDay.length < 2) return null;
  final best = perDay.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (best.value < 2) return null;
  return "${best.value} on ${DateFormat.MMMMd().format(best.key)} alone";
}

typedef _Cover = ({String? url, String label});

/// The colors of a picture, all from the app's accent.
enum _Ink {
  bold,
  calm,
  warm,
  dark;

  /// Behind everything, what is written on it, and what stands out.
  ({Color page, Color text, Color accent, Color onAccent}) of(
    BuildContext context,
  ) {
    final colors = Theme.of(context).colorScheme;
    return switch (this) {
      bold => (
        page: colors.primary,
        text: colors.onPrimary,
        accent: colors.onPrimary,
        onAccent: colors.primary,
      ),
      calm => (
        page: colors.secondaryContainer,
        text: colors.onSecondaryContainer,
        accent: colors.onSecondaryContainer,
        onAccent: colors.secondaryContainer,
      ),
      warm => (
        page: colors.tertiaryContainer,
        text: colors.onTertiaryContainer,
        accent: colors.onTertiaryContainer,
        onAccent: colors.tertiaryContainer,
      ),
      dark => (
        page: colors.surfaceContainer,
        text: colors.onSurface,
        accent: colors.primary,
        onAccent: colors.onPrimary,
      ),
    };
  }
}

/// What all pictures share: the colors, a large star from the logo behind the
/// content, the period above and the app's name below.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.ink,
    required this.child,
    this.period,
    this.star = const Offset(330, 90),
  });

  final _Ink ink;
  final String? period;
  final Widget child;

  /// The middle of the star. Parts of it are outside the picture.
  final Offset star;

  static const _logo = "assets/branding/takion_logo.svg";

  @override
  Widget build(BuildContext context) {
    final colors = ink.of(context);
    SvgPicture logo(double size, Color color) => SvgPicture.asset(
      _logo,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
    return MediaQuery(
      // A picture looks the same whatever the phone's text size.
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: DefaultTextStyle(
        style: Theme.of(
          context,
        ).textTheme.bodyLarge!.copyWith(color: colors.text, height: 1.2),
        child: ColoredBox(
          color: colors.page,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fromRect(
                  rect: Rect.fromCircle(center: star, radius: 210),
                  child: logo(420, colors.accent.withValues(alpha: 0.08)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 32, 28, 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (period case final period?)
                        Text(
                          period,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Expanded(child: child),
                      const SizedBox(height: 20),
                      Row(
                        spacing: 8,
                        children: [
                          logo(20, colors.accent),
                          const Text(
                            "Takion",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _title = TextStyle(fontSize: 36, fontWeight: FontWeight.w800, height: 1);

/// A number as large as the picture is wide, at most [height] tall.
class _Huge extends StatelessWidget {
  const _Huge(this.text, {this.height = 150});

  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: FittedBox(
      alignment: Alignment.bottomLeft,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 150,
          fontWeight: FontWeight.w800,
          height: 1,
          letterSpacing: -4,
        ),
      ),
    ),
  );
}

class _CoverImage extends StatelessWidget {
  const _CoverImage(this.cover, {this.radius = 10});

  final _Cover cover;
  final double radius;

  @override
  Widget build(BuildContext context) => EntityCover(
    imageUrl: cover.url,
    placeholderLabel: cover.label,
    borderRadius: radius,
    // Nothing may still be fading in when the picture is taken.
    fadeInDuration: Duration.zero,
    fadeOutDuration: Duration.zero,
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.period,
    required this.stats,
    required this.covers,
  });

  final String period;
  final ReadingPeriodStats stats;
  final List<_Cover> covers;

  @override
  Widget build(BuildContext context) {
    final colors = _Ink.dark.of(context);
    final top = stats.rankings.series.firstOrNull;
    final number = NumberFormat.decimalPattern();
    Widget figure(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              height: 1.1,
              color: colors.accent,
            ),
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 15)),
      ],
    );
    final figures = [
      figure(
        number.format(stats.reads),
        stats.reads == 1 ? "comic read" : "comics read",
      ),
      figure(number.format(stats.seriesRead), "series"),
      if (stats.activeDays > 0)
        figure(
          number.format(stats.activeDays),
          stats.activeDays == 1 ? "reading day" : "reading days",
        ),
      if (stats.averageRating case final average?)
        figure(average.toStringAsFixed(1), "average rating"),
    ];

    return _Frame(
      ink: _Ink.dark,
      period: period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          const Text("My comics", style: _title),
          if (covers.length >= 3)
            Expanded(
              child: Center(
                child: FittedBox(
                  child: CoverFan(
                    cardWidth: 112,
                    radius: 10,
                    edgeColor: colors.page,
                    cards: [
                      for (final cover in covers.take(5)) _CoverImage(cover),
                    ],
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(height: 12),
          for (var i = 0; i < figures.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(child: figures[i]),
                  if (i + 1 < figures.length) Expanded(child: figures[i + 1]),
                ],
              ),
            ),
          if (top != null) ...[
            const Text("Most read", style: TextStyle(fontSize: 15)),
            Text(
              top.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}

/// A number, and how it spread over the period as comics on a shelf.
class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.period,
    required this.ink,
    required this.total,
    required this.label,
    required this.trend,
    this.note,
  });

  final String period;
  final _Ink ink;
  final int total;
  final String label;
  final List<TrendPoint> trend;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colors = ink.of(context);
    final highest = trend.fold(0, (most, point) => math.max(most, point.count));
    return _Frame(
      ink: ink,
      period: period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          _Huge(NumberFormat.decimalPattern().format(total)),
          Text(label, style: _title),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(note, style: const TextStyle(fontSize: 18)),
            ),
          const SizedBox(height: 24),
          if (highest > 0)
            Expanded(
              child: CustomPaint(
                size: Size.infinite,
                painter: _ShelfPainter(
                  trend: trend,
                  highest: highest,
                  color: colors.accent,
                  // This context is above the frame, which sets the color.
                  style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
            )
          else
            const Spacer(),
        ],
      ),
    );
  }
}

class _ShelfPainter extends CustomPainter {
  const _ShelfPainter({
    required this.trend,
    required this.highest,
    required this.color,
    required this.style,
  });

  final List<TrendPoint> trend;
  final int highest;
  final Color color;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    const labels = 24.0;
    final place = size.width / trend.length;
    final gap = math.min(6.0, place * 0.22);
    final width = place - gap;
    final bottom = size.height - labels;
    final paint = Paint();
    final radius = Radius.circular(math.min(width / 2, 5));
    for (final (i, point) in trend.indexed) {
      final left = i * place + gap / 2;
      // A day without any stays as an empty place on the shelf.
      final height = point.count == 0
          ? 4.0
          : math.max(14.0, point.count / highest * bottom);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, bottom - height, width, height),
          point.count == 0 ? const Radius.circular(2) : radius,
        ),
        paint..color = color.withValues(alpha: point.count == 0 ? 0.3 : 1),
      );
      final wide = _layout(point.label);
      final text = wide.width <= place || point.label == point.shortLabel
          ? wide
          : _layout(point.shortLabel);
      text.paint(
        canvas,
        Offset(
          (left + width / 2 - text.width / 2).clamp(0, size.width - text.width),
          bottom + 8,
        ),
      );
    }
  }

  TextPainter _layout(String label) => TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_ShelfPainter old) =>
      old.trend != trend || old.color != color || old.style != style;
}

class _CoversCard extends StatelessWidget {
  const _CoversCard({required this.period, required this.covers});

  final String period;
  final List<_Cover> covers;

  @override
  Widget build(BuildContext context) {
    // Only whole rows.
    final columns = covers.length >= 6 ? 3 : 2;
    final shown = covers.take(
      covers.length < columns
          ? covers.length
          : covers.length ~/ columns * columns,
    );
    final rows = [
      for (var i = 0; i < shown.length; i += columns)
        shown.skip(i).take(columns).toList(),
    ];
    return _Frame(
      ink: _Ink.warm,
      period: period,
      star: const Offset(20, 560),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          const Text("What I read", style: _title),
          const SizedBox(height: 18),
          Expanded(
            child: FittedBox(
              child: SizedBox(
                width: 304,
                child: Column(
                  spacing: 10,
                  children: [
                    for (final row in rows)
                      Row(
                        spacing: 10,
                        children: [
                          for (final cover in row)
                            Expanded(child: _CoverImage(cover)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopSeriesCard extends ConsumerWidget {
  const _TopSeriesCard({required this.period, required this.series});

  final String period;
  final List<RankedEntity> series;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = series.first;
    final cover = ref.watch(seriesCoverImageProvider(top.id)).value;
    return _Frame(
      ink: _Ink.dark,
      period: period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          const Text("My top series", style: _title),
          const SizedBox(height: 18),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 14,
              children: [
                Flexible(
                  flex: 3,
                  child: _CoverImage((
                    url: cover,
                    label: initials(top.name),
                  ), radius: 14),
                ),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Huge("${top.count}", height: 64),
                      Text(
                        top.count == 1 ? "comic" : "comics",
                        style: const TextStyle(fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            top.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          if (series.length > 1) const SizedBox(height: 12),
          for (final (i, other) in series.skip(1).take(3).indexed)
            _RankRow(place: i + 2, entity: other),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.place, required this.entity, this.size = 17});

  final int place;
  final RankedEntity entity;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: size * 0.28),
    child: Row(
      children: [
        SizedBox(
          width: size * 1.6,
          child: Text(
            "$place",
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: Text(
            entity.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          "${entity.count}",
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// The top five of something without pictures of its own. The first is in
/// large letters.
class _RankingCard extends StatelessWidget {
  const _RankingCard({
    required this.period,
    required this.title,
    required this.ink,
    required this.entities,
  });

  final String period;
  final String title;
  final _Ink ink;
  final List<RankedEntity> entities;

  @override
  Widget build(BuildContext context) {
    final colors = ink.of(context);
    final top = entities.first;
    return _Frame(
      ink: ink,
      period: period,
      star: const Offset(340, 360),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontSize: 20)),
          const Spacer(),
          // One word to a line, as large as the longest allows.
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 210),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                top.name.trim().split(RegExp(r"\s+")).join("\n"),
                style: TextStyle(
                  fontSize: 76,
                  fontWeight: FontWeight.w800,
                  height: 0.98,
                  letterSpacing: -1.5,
                  color: colors.accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            top.count == 1 ? "in 1 comic" : "in ${top.count} comics",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          for (final (i, other) in entities.skip(1).take(4).indexed)
            _RankRow(place: i + 2, entity: other, size: 19),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.period, required this.stats});

  final String period;
  final ReadingPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = _Ink.bold.of(context);
    final days = stats.activeDays;
    return _Frame(
      ink: _Ink.bold,
      period: period,
      star: const Offset(10, 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.accent,
                    shape: StatusIndicatorIcons.seal,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: 0.62,
                    heightFactor: 0.7,
                    child: Column(
                      children: [
                        Icon(
                          Icons.local_fire_department,
                          size: 48,
                          color: colors.onAccent,
                        ),
                        Expanded(
                          child: FittedBox(
                            child: Text(
                              "${stats.bestStreak}",
                              style: TextStyle(
                                fontSize: 120,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: colors.onAccent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Text("days in a row", style: _title),
          const SizedBox(height: 12),
          Text(
            days == 1 ? "I read on 1 day" : "I read on $days days in all",
            style: const TextStyle(fontSize: 18),
          ),
        ],
      ),
    );
  }
}

class _RatingsCard extends StatelessWidget {
  const _RatingsCard({
    required this.period,
    required this.average,
    required this.ratings,
  });

  final String period;
  final double average;
  final Map<int, int> ratings;

  @override
  Widget build(BuildContext context) {
    final colors = _Ink.warm.of(context);
    final count = ratings.values.fold(0, (sum, value) => sum + value);
    final most = ratings.values.fold(1, math.max);
    return _Frame(
      ink: _Ink.warm,
      period: period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          _Huge(average.toStringAsFixed(1)),
          const Text("stars on average", style: _title),
          const SizedBox(height: 12),
          Text(
            count == 1 ? "from 1 comic" : "from $count comics",
            style: const TextStyle(fontSize: 18),
          ),
          const Spacer(),
          for (var stars = 5; stars >= 1; stars--)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    child: Text(
                      "$stars",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.star_rounded, size: 18, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: math.max(
                          0.015,
                          (ratings[stars] ?? 0) / most,
                        ),
                        child: Container(
                          height: 18,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(
                              alpha: (ratings[stars] ?? 0) == 0 ? 0.3 : 1,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      "${ratings[stars] ?? 0}",
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The library as a bookcase of a hundred comics, with the part that has been
/// read in the accent color.
class _LibraryCard extends StatelessWidget {
  const _LibraryCard({required this.totals});

  final CollectionStats totals;

  @override
  Widget build(BuildContext context) {
    final colors = _Ink.dark.of(context);
    final known = totals.readCount + totals.unreadCount;
    final percent = known == 0
        ? 0
        : (totals.readCount * 100 / known).round().clamp(0, 100);
    return _Frame(
      ink: _Ink.dark,
      period: "My library",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          _Huge(
            NumberFormat.decimalPattern().format(totals.totalItems),
            height: 110,
          ),
          Text(
            totals.totalItems == 1 ? "comic" : "comics",
            style: _title.copyWith(color: colors.accent),
          ),
          const Spacer(),
          for (var shelf = 0; shelf < 4; shelf++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ComicSpines(
                total: 25,
                read: (percent - shelf * 25).clamp(0, 25),
                height: 40,
              ),
            ),
          const SizedBox(height: 6),
          Text(
            "$percent% read",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({required this.totals});

  final CollectionStats totals;

  @override
  Widget build(BuildContext context) {
    final count = NumberFormat.decimalPattern().format(totals.totalItems);
    return _Frame(
      ink: _Ink.bold,
      period: "My library",
      star: const Offset(340, 570),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          const Text("My comics are worth", style: _title),
          const SizedBox(height: 12),
          // Cents make the number smaller than it needs to be.
          _Huge(totals.totalValue.split(".").first, height: 130),
          const SizedBox(height: 12),
          Text(
            totals.totalItems == 1 ? "for 1 comic" : "for $count comics",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const Spacer(flex: 2),
        ],
      ),
    );
  }
}
