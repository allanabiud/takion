import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";

/// A cover that comes with the app, for pages shown before there is a library.
class BundledCover extends StatelessWidget {
  const BundledCover(this.name, {super.key, this.radius = AppRadius.cover});

  final String name;
  final double radius;

  static const absoluteFlash = "absolute_flash";
  static const ghostSpider = "ghost_spider";
  static const descender = "descender";

  /// Neighbors differ in publisher and color.
  static const all = [
    "radiant_black",
    "absolute_batman",
    ghostSpider,
    "monstress",
    "immortal_hulk",
    "absolute_superman",
    "daredevil",
    "department_of_truth",
    "absolute_wonder_woman",
    "ultimate_spider_man",
    "nightwing",
    "ms_marvel",
    descender,
    "house_of_x",
    absoluteFlash,
    "black_hammer",
  ];

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Image.asset(
        "assets/images/onboarding/$name.webp",
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        frameBuilder: (context, child, frame, isLoaded) => isLoaded
            ? child
            : AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: AppMotion.of(context, AppMotion.fadeDuration),
                child: child,
              ),
      ),
    ),
  );
}

/// Columns of covers that drift slowly past each other. They are dimmed a
/// little with the color of the page, and fade into it at the bottom, where the text starts. Fills the space it gets.
class CoverWall extends StatefulWidget {
  const CoverWall({super.key, this.urls = const []});

  /// The user's own covers. The ones that come with the app fill the rest.
  final List<String> urls;

  @override
  State<CoverWall> createState() => _CoverWallState();
}

class _CoverWallState extends State<CoverWall>
    with SingleTickerProviderStateMixin {
  static const _rows = 4;
  static const _gap = 8.0;
  static const _dim = 0.35;
  static const _clear = 6.0;

  /// Where each column starts, as a part of a cover.
  static const _starts = [0.55, 0.15, 0.7, 0.35];

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).scaffoldBackgroundColor;
    final screen = MediaQuery.sizeOf(context);
    final tile = AppSpacing.of(context).cover(112);
    final step = tile * 1.5 + _gap;
    final columns = ((screen.width + _gap) / (tile + _gap)).ceil();
    final rows = _rows + (screen.height / step).ceil() + 1;
    final covers = [
      for (final url in widget.urls)
        EntityCover(key: ValueKey(url), imageUrl: url, cacheWidth: 400),
      for (final name in BundledCover.all) BundledCover(name),
    ];

    Widget column(int x) {
      final start = _starts[x % _starts.length] * step;
      final tiles = RepaintBoundary(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var y = 0; y < rows; y++)
              Padding(
                padding: const EdgeInsets.only(bottom: _gap),
                child: SizedBox(
                  width: tile,
                  height: tile * 1.5,
                  child: covers[(x + y % _rows * columns) % covers.length],
                ),
              ),
          ],
        ),
      );
      return AnimatedBuilder(
        animation: _controller,
        child: tiles,
        builder: (context, child) {
          // After one round of its covers, a column looks as it did before.
          final way = x.isEven ? _controller.value : 1 - _controller.value;
          final moved = (start + way * _rows * step) % (_rows * step);
          return Transform.translate(offset: Offset(0, -moved), child: child);
        },
      );
    }

    return ExcludeSemantics(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The covers end short of the bottom and the fade is solid
            // before it, so only the fade reaches the edge. Where both did,
            // the stretch of a scroll showed a line of covers at the edge.
            Positioned.fill(
              bottom: _clear,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: _gap,
                    children: [for (var x = 0; x < columns; x++) column(x)],
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.55, 0.78, 0.92, 0.97, 1],
                  colors: [
                    for (final alpha in const [
                      _dim,
                      _dim,
                      0.55,
                      0.82,
                      1.0,
                      1.0,
                    ])
                      page.withValues(alpha: alpha),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
