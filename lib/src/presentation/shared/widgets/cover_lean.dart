import "dart:math" as math;
import "dart:ui" show lerpDouble;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/page_visits.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/cover_fan.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";

/// Where a [CoverLean] keeps its covers.
enum CoverLeanShape {
  /// A row along the end half of a wide tile, beside its text: up to four.
  row,

  /// A smaller row, as in the halves of a split tile: up to three.
  smallRow,

  /// Three in the bottom corner at the end of a small tile, below its name
  /// and beside its number.
  corner,
}

/// Covers that lean in from the end of a tile, in the half its text leaves.
/// They are fully in view, never faded, so the text keeps to the other half.
///
/// The first cover is in front, against the edge and running past it. With
/// fewer than the stack takes, blank cards stand behind them so it keeps its
/// shape. When it [opens], the stack starts at the front cover and spreads
/// out towards the text.
///
/// Fills its parent, so put it in a [Positioned.fill] behind the tile's text.
class CoverLean extends StatelessWidget {
  CoverLean.urls({
    super.key,
    required List<String?> urls,
    required this.cardWidth,
    required this.color,
    this.shape = CoverLeanShape.row,
    this.blankColor,
    this.opens = false,
  }) : cards = [
         for (final url in urls.take(shape.slots))
           url == null
               ? null
               : EntityCover(
                   key: ValueKey(url),
                   imageUrl: url,
                   borderRadius: _radius,
                   cacheWidth: 200,
                 ),
       ];

  /// Front first. Null stands for a comic whose cover is not known.
  final List<Widget?> cards;
  final double cardWidth;

  /// The tile's color, drawn around each cover.
  final Color color;
  final CoverLeanShape shape;

  /// The color of the blank cards. The tile's highest surface by default.
  final Color? blankColor;

  /// Whether it spreads out when it is first shown.
  final bool opens;

  static const double _radius = AppRadius.inner;
  static const double _edge = 2;

  /// The space between the text's half and the back card.
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final blank =
        blankColor ?? Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget build(double amount, Size size) {
      final places = _places(size);
      final home = places.last;
      final shown = places.length;
      final fillers = shown - cards.length;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown; i++)
            _buildCard(
              place: places[i],
              home: home,
              amount: amount,
              // Back to front, so the first cover is drawn last.
              child: i < fillers
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: blank,
                        borderRadius: BorderRadius.circular(_radius),
                      ),
                    )
                  : cards[shown - 1 - i] ?? const CoverFanBlank(),
              isRtl: isRtl,
            ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (!opens) return build(1, size);
        return TweenAnimationBuilder<double>(
          // Opens again each time the user comes to the page.
          key: ValueKey(PageVisits.of(context)),
          tween: Tween(begin: 0, end: 1),
          duration: AppMotion.of(context, AppMotion.expressiveDuration),
          curve: AppMotion.expressive,
          builder: (context, amount, _) => build(amount, size),
        );
      },
    );
  }

  /// Where each card goes, back to front, measured from the tile's start and
  /// top. The back one starts just past the middle and the front one runs
  /// past the end, with the rest spread evenly between them.
  List<_Place> _places(Size size) {
    final slots = shape.slots;
    // Never fewer than three, so a stack of one or two keeps its shape.
    final shown = math.max(cards.length, math.min(3, slots));
    final height = cardWidth * 1.5;
    final front = size.width - cardWidth * (1 - shape.overhang);
    final back = math.min(size.width / 2 + _gap, front);
    return [
      for (var i = slots - shown; i < slots; i++)
        (
          // Spread over the whole half however many there are.
          x: back + (front - back) * (i - slots + shown) / (shown - 1),
          y: shape == CoverLeanShape.corner
              ? size.height - height + cardWidth * shape.ys[i]
              : cardWidth * shape.ys[i],
          degrees: shape.degrees[i],
        ),
    ];
  }

  Widget _buildCard({
    required _Place place,
    required _Place home,
    required double amount,
    required Widget child,
    required bool isRtl,
  }) {
    final degrees = lerpDouble(home.degrees, place.degrees, amount)!;
    return PositionedDirectional(
      start: lerpDouble(home.x, place.x, amount)! - _edge,
      top: lerpDouble(home.y, place.y, amount)! - _edge,
      width: cardWidth + 2 * _edge,
      height: cardWidth * 1.5 + 2 * _edge,
      child: Transform.rotate(
        angle: (isRtl ? -degrees : degrees) * math.pi / 180,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(_radius + _edge),
          ),
          child: Padding(padding: const EdgeInsets.all(_edge), child: child),
        ),
      ),
    );
  }
}

extension on CoverLeanShape {
  int get slots => switch (this) {
    CoverLeanShape.row => 4,
    CoverLeanShape.smallRow => 3,
    CoverLeanShape.corner => 3,
  };

  /// How much of the front card runs past the end, as a part of its width.
  double get overhang => switch (this) {
    CoverLeanShape.row => 0.15,
    CoverLeanShape.smallRow => 0.11,
    CoverLeanShape.corner => 0.34,
  };

  /// How far down each card is, back to front, as parts of a card's width:
  /// from the top in rows, and from resting on the bottom in the corner.
  List<double> get ys => switch (this) {
    CoverLeanShape.row => const [0.125, 0.25, 0.05, 0.175],
    CoverLeanShape.smallRow => const [0.35, 0.13, 0.26],
    CoverLeanShape.corner => const [0.1, -0.13, 0],
  };

  List<double> get degrees => switch (this) {
    CoverLeanShape.row => const [-5, 0, 5, 10],
    CoverLeanShape.smallRow => const [0, 5, 10],
    CoverLeanShape.corner => const [0, 5, 10],
  };
}

typedef _Place = ({double x, double y, double degrees});
