import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// Pull to refresh with the app's own [StarLoader] in a round badge, which
/// follows the finger down and keeps turning while the page refreshes.
///
/// The pull itself is [RefreshIndicator]'s, so it feels like every other
/// Android app; only what is drawn is different.
class ExpressiveRefreshIndicator extends StatefulWidget {
  const ExpressiveRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  /// How far down the badge rests while refreshing.
  static const double restingOffset = 56;

  @override
  State<ExpressiveRefreshIndicator> createState() =>
      _ExpressiveRefreshIndicatorState();
}

class _ExpressiveRefreshIndicatorState extends State<ExpressiveRefreshIndicator>
    with SingleTickerProviderStateMixin {
  /// How far the pull has come, where 1 is far enough to refresh.
  final _pull = ValueNotifier<double>(0);
  RefreshIndicatorStatus? _status;
  double _dragged = 0;

  /// Moves the badge to rest while refreshing, and away when done.
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: AppMotion.standardDuration,
  )..addListener(() => _pull.value = _settle.value);

  @override
  void dispose() {
    _settle.dispose();
    _pull.dispose();
    super.dispose();
  }

  void _onStatus(RefreshIndicatorStatus? status) {
    _status = status;
    switch (status) {
      case RefreshIndicatorStatus.snap:
      case RefreshIndicatorStatus.refresh:
        _settle
          ..value = math.min(_pull.value, 1.4)
          ..duration = AppMotion.of(context, AppMotion.standardDuration)
          ..animateTo(1, curve: AppMotion.standard);
      case RefreshIndicatorStatus.done:
      case RefreshIndicatorStatus.canceled:
      case null:
        _dragged = 0;
        _settle
          ..value = math.min(_pull.value, 1.4)
          ..duration = AppMotion.of(context, AppMotion.fadeDuration)
          ..animateTo(0, curve: AppMotion.fade);
      case RefreshIndicatorStatus.drag:
      case RefreshIndicatorStatus.armed:
        break;
    }
  }

  /// Follows the overscroll at the top, as [RefreshIndicator] does.
  bool _onScroll(ScrollNotification notification) {
    final isDragging =
        _status == RefreshIndicatorStatus.drag ||
        _status == RefreshIndicatorStatus.armed;
    if (!isDragging || notification.depth != 0) return false;
    final extent = notification.metrics.viewportDimension;
    if (notification is OverscrollNotification) {
      _dragged -= notification.overscroll;
    } else if (notification is ScrollUpdateNotification) {
      _dragged -= notification.scrollDelta ?? 0;
    }
    _dragged = math.max(0, _dragged);
    // The pull that arms a refresh is a quarter of the page's height.
    _pull.value = _dragged / (extent * 0.25);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: _onStatus,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.child,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: ValueListenableBuilder<double>(
              valueListenable: _pull,
              builder: (context, pull, _) {
                if (pull <= 0) return const SizedBox.shrink();
                final shown = pull.clamp(0.0, 1.0);
                // Slows down past the point that refreshes.
                final travel = pull <= 1
                    ? pull
                    : 1 + (1 - 1 / (1 + (pull - 1)));
                return Transform.translate(
                  offset: Offset(
                    0,
                    ExpressiveRefreshIndicator.restingOffset * travel - 44,
                  ),
                  child: Center(
                    child: Opacity(
                      opacity: shown,
                      child: Transform.scale(
                        scale: 0.5 + 0.5 * shown,
                        child: Material(
                          color: colors.primaryContainer,
                          shape: const CircleBorder(),
                          elevation: 3,
                          child: SizedBox.square(
                            dimension: 44,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: StarLoader(
                                size: 28,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
