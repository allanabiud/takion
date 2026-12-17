import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/page_visits.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";

/// Covers spread out like cards in a hand. The first is in front, in the
/// middle, and the others come out from behind it on both sides.
class CoverFan extends StatelessWidget {
  const CoverFan({
    super.key,
    required this.cards,
    required this.cardWidth,
    this.step = 0.42,
    this.degrees = 9,
    this.radius = AppRadius.inner,
    this.edgeColor,
    this.opens = false,
  });

  /// A fan of pictures. Null stands for one that is not known yet.
  CoverFan.urls({
    super.key,
    required List<String?> urls,
    required this.cardWidth,
    this.step = 0.42,
    this.degrees = 9,
    this.radius = AppRadius.inner,
    this.edgeColor,
    this.opens = false,
  }) : cards = [
         for (final url in urls)
           url == null
               ? const CoverFanBlank()
               : EntityCover(
                   key: ValueKey(url),
                   imageUrl: url,
                   borderRadius: radius,
                   cacheWidth: 200,
                 ),
       ];

  final List<Widget> cards;
  final double cardWidth;

  /// How far each card is from the one before, as a part of its width.
  final double step;

  /// How much each card is turned more than the one before.
  final double degrees;
  final double radius;

  /// The color behind the fan, which is drawn around each card to keep it
  /// apart from the ones it covers.
  final Color? edgeColor;

  /// Whether the fan opens when it is first shown. Not for rows of a list,
  /// where it would happen on every scroll.
  final bool opens;

  static const double _edge = 2;

  /// The size of a fan of [count] cards.
  static Size sizeFor({
    required int count,
    required double cardWidth,
    double step = 0.42,
    double degrees = 9,
  }) {
    final fan = _Geometry(count, cardWidth, step, degrees);
    return Size(fan.width, fan.height);
  }

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final fan = _Geometry(cards.length, cardWidth, step, degrees);
    if (!opens) return _build(fan, 1);
    return TweenAnimationBuilder<double>(
      // Opens again each time the user comes to the page.
      key: ValueKey(PageVisits.of(context)),
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.of(context, AppMotion.expressiveDuration),
      curve: AppMotion.expressive,
      builder: (context, amount, _) => _build(fan, amount),
    );
  }

  Widget _build(_Geometry fan, double amount) {
    final order = fan.places;
    return SizedBox(
      width: fan.width,
      height: fan.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = cards.length - 1; i >= 0; i--)
            Positioned(
              left: (fan.width - cardWidth) / 2 + fan.x(order[i]) * amount,
              top: fan.top + fan.y(order[i]) * amount,
              width: cardWidth,
              height: cardWidth * 1.5,
              child: Transform.rotate(
                angle: fan.angle(order[i]) * amount,
                child: _buildCard(cards[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCard(Widget card) => switch (edgeColor) {
    null => card,
    final color => Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        Positioned(
          left: -_edge,
          top: -_edge,
          right: -_edge,
          bottom: -_edge,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(radius + _edge),
            ),
          ),
        ),
        card,
      ],
    ),
  };
}

/// The back of a card in a [CoverFan].
class CoverFanBlank extends StatelessWidget {
  const CoverFanBlank({super.key, this.radius = AppRadius.inner});

  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Where the cards go: on a circle around a point below them.
class _Geometry {
  _Geometry(this.count, this.cardWidth, double step, double degrees)
    : _angle = degrees * math.pi / 180,
      _circle = cardWidth * step / math.sin(degrees * math.pi / 180);

  final int count;
  final double cardWidth;
  final double _angle;
  final double _circle;

  double get _last => (count - 1) / 2;

  double angle(double place) => place * _angle;
  double x(double place) => _circle * math.sin(angle(place));
  double y(double place) => _circle * (1 - math.cos(angle(place)));

  double get _halfHeight =>
      cardWidth *
      (0.75 * math.cos(angle(_last)) + 0.5 * math.sin(angle(_last)));

  double get width =>
      2 * x(_last) +
      cardWidth * (math.cos(angle(_last)) + 1.5 * math.sin(angle(_last)));

  /// The room above a card that is not turned, for the corners of those that
  /// are.
  double get top {
    var highest = 0.0;
    for (final place in places) {
      final turn = angle(place.abs());
      final half = cardWidth * (0.75 * math.cos(turn) + 0.5 * math.sin(turn));
      highest = math.max(highest, half - cardWidth * 0.75 - y(place));
    }
    return highest;
  }

  double get height => top + cardWidth * 0.75 + y(_last) + _halfHeight;

  /// The place of each card, counted from the middle: the first is as close to
  /// it as can be.
  List<double> get places => [
    for (var i = 0; i < count; i++)
      if (count.isOdd)
        (i.isOdd ? 1.0 : -1.0) * ((i + 1) ~/ 2)
      else
        (i.isOdd ? 1.0 : -1.0) * (i ~/ 2 + 0.5),
  ];
}
