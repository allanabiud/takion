import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";

/// Swaps a page's loading layout for its content without disturbing a cover
/// that is flying to the page.
///
/// The cover flies to the [Hero] the page starts with. If that one is replaced
/// on the way, the cover shows twice, so both layouts must give their cover the
/// same key. Android also moves a still picture of the page, taken when it
/// first shows. Content that is ready by then is part of it, and anything later
/// waits for the page to land, where building it cannot make the cover stutter.
class RouteArrival extends StatefulWidget {
  const RouteArrival({super.key, required this.isReady, required this.builder});

  /// Whether there is content to show.
  final bool isReady;

  final Widget Function(
    BuildContext context,
    bool showContent,
    GlobalKey coverKey,
  )
  builder;

  @override
  State<RouteArrival> createState() => _RouteArrivalState();
}

class _RouteArrivalState extends State<RouteArrival> {
  final _coverKey = GlobalKey();
  ModalRoute<Object?>? _route;
  Animation<double>? _animation;
  bool _showContent = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _animation?.removeStatusListener(_onStatus);
    _route = route;
    _animation = route?.animation?..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_showContent) setState(() {});
  }

  /// The very first frame is built offstage, to find where covers land.
  bool get _isMoving {
    final value = _animation?.value ?? 1;
    return !(_route?.offstage ?? false) && value > 0.03 && value < 1;
  }

  @override
  void dispose() {
    _animation?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _showContent = _showContent || (widget.isReady && !_isMoving);
    return widget.builder(context, _showContent, _coverKey);
  }
}

/// Fades its child in where it replaces a loading layout. On a page that is
/// only now arriving, it is there from the start.
class FadeInOnce extends StatefulWidget {
  const FadeInOnce({super.key, required this.child});

  final Widget child;

  @override
  State<FadeInOnce> createState() => _FadeInOnceState();
}

class _FadeInOnceState extends State<FadeInOnce> {
  bool? _fades;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _fades ??=
        route == null ||
        (!route.offstage && (route.animation?.isCompleted ?? true));
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: _fades! ? 0 : 1, end: 1),
    duration: AppMotion.of(context, AppMotion.fadeDuration),
    curve: AppMotion.fade,
    builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
    child: widget.child,
  );
}
