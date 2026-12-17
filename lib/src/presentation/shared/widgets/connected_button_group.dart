import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";

class ConnectedButton<T> {
  const ConnectedButton({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// A row of choices where the chosen one turns fully round.
class ConnectedButtonGroup<T> extends StatelessWidget {
  const ConnectedButtonGroup({
    super.key,
    required this.buttons,
    required this.selected,
    required this.onSelected,
    this.offColor,
  });

  final List<ConnectedButton<T>> buttons;
  final T selected;
  final ValueChanged<T>? onSelected;

  /// For the buttons that are not chosen, where the usual color would not
  /// stand out from what is behind them.
  final Color? offColor;

  @override
  Widget build(BuildContext context) {
    // Labels that grow too much would shrink again, each to its own size.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            for (final (index, button) in buttons.indexed)
              Expanded(
                child: ConnectedToggle(
                  label: button.label,
                  icon: button.icon,
                  isOn: button.value == selected,
                  isFirst: index == 0,
                  isLast: index == buttons.length - 1,
                  isChoice: true,
                  offColor: offColor,
                  onTap: onSelected == null
                      ? null
                      : () {
                          if (button.value != selected) {
                            onSelected!(button.value);
                          }
                        },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// More choices than fit across the page, as one connected group that scrolls
/// sideways and keeps the chosen one in view.
class ConnectedScrollGroup<T> extends StatefulWidget {
  const ConnectedScrollGroup({
    super.key,
    required this.buttons,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.offColor,
  });

  final List<ConnectedButton<T>> buttons;
  final T selected;
  final ValueChanged<T> onSelected;
  final EdgeInsets padding;
  final Color? offColor;

  @override
  State<ConnectedScrollGroup<T>> createState() =>
      _ConnectedScrollGroupState<T>();
}

class _ConnectedScrollGroupState<T> extends State<ConnectedScrollGroup<T>> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _showSelected(animate: false);
  }

  @override
  void didUpdateWidget(ConnectedScrollGroup<T> old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _showSelected(animate: true);
  }

  void _showSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _selectedKey.currentContext;
      if (!mounted || button == null) return;
      Scrollable.ensureVisible(
        button,
        alignment: 0.5,
        duration: animate
            ? AppMotion.of(context, AppMotion.standardDuration)
            : Duration.zero,
        curve: AppMotion.standard,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final buttons = widget.buttons;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: AppSpacing.of(context).insets(widget.padding),
      child: Row(
        spacing: 3,
        children: [
          for (final (index, button) in buttons.indexed)
            IntrinsicWidth(
              key: button.value == widget.selected ? _selectedKey : null,
              child: ConnectedToggle(
                label: button.label,
                icon: button.icon,
                isOn: button.value == widget.selected,
                isFirst: index == 0,
                isLast: index == buttons.length - 1,
                isChoice: true,
                offColor: widget.offColor,
                horizontalPadding: 16,
                onTap: () {
                  if (button.value != widget.selected) {
                    widget.onSelected(button.value);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// The tabs of a page, as a connected group below its title.
class ConnectedTabBar extends StatefulWidget implements PreferredSizeWidget {
  const ConnectedTabBar({
    super.key,
    required this.labels,
    this.controller,
    this.isScrollable = false,
  });

  final List<String> labels;

  /// The nearest [DefaultTabController] if null.
  final TabController? controller;

  /// For more tabs than fit next to each other.
  final bool isScrollable;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  State<ConnectedTabBar> createState() => _ConnectedTabBarState();
}

class _ConnectedTabBarState extends State<ConnectedTabBar> {
  TabController? _tabs;
  int _selected = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow(widget.controller ?? DefaultTabController.of(context));
  }

  @override
  void didUpdateWidget(ConnectedTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow(widget.controller ?? DefaultTabController.of(context));
  }

  @override
  void dispose() {
    _tabs?.animation?.removeListener(_onMove);
    super.dispose();
  }

  void _follow(TabController tabs) {
    if (identical(tabs, _tabs)) return;
    _tabs?.animation?.removeListener(_onMove);
    _tabs = tabs..animation!.addListener(_onMove);
    _selected = _selectedOf(tabs);
  }

  // Changes halfway through a swipe, when the new page fills more of the
  // screen than the old one.
  static int _selectedOf(TabController tabs) =>
      tabs.indexIsChanging ? tabs.index : tabs.animation!.value.round();

  /// Runs on every frame of a swipe, but only rebuilds when the tab that
  /// shows as chosen changes.
  void _onMove() {
    final selected = _selectedOf(_tabs!);
    if (selected != _selected) setState(() => _selected = selected);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs!;
    final buttons = [
      for (final (i, label) in widget.labels.indexed)
        ConnectedButton(value: i, label: label),
    ];
    return SizedBox(
      height: widget.preferredSize.height,
      child: Center(
        child: widget.isScrollable
            ? ConnectedScrollGroup(
                buttons: buttons,
                selected: _selected,
                onSelected: tabs.animateTo,
              )
            : SpacedPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ConnectedButtonGroup(
                  buttons: buttons,
                  selected: _selected,
                  onSelected: tabs.animateTo,
                ),
              ),
      ),
    );
  }
}

/// One button of a connected group. On its own, it can be switched on and off.
class ConnectedToggle extends StatefulWidget {
  const ConnectedToggle({
    super.key,
    required this.label,
    required this.isOn,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
    this.icon,
    this.isChoice = false,
    this.isButton = false,
    this.stacked = false,
    this.horizontalPadding = 8,
    this.onColor,
    this.onForeground,
    this.offColor,
    this.offForeground,
  });

  final String label;
  final IconData? icon;
  final bool isOn;
  final bool isFirst;
  final bool isLast;

  /// Whether exactly one button of the group is on.
  final bool isChoice;

  /// Whether it starts something, rather than being on or off.
  final bool isButton;

  /// Puts the icon above the label.
  final bool stacked;
  final double horizontalPadding;
  final Color? onColor;
  final Color? onForeground;
  final Color? offColor;
  final Color? offForeground;
  final VoidCallback? onTap;

  @override
  State<ConnectedToggle> createState() => _ConnectedToggleState();
}

/// Changes shape and color with one controller that only repaints, so a
/// group of buttons does not rebuild or lay out again on every frame.
class _ConnectedToggleState extends State<ConnectedToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  final _radius = BorderRadiusTween();
  final _color = ColorTween();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  BorderRadius get _targetRadius {
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    return widget.isOn
        ? const BorderRadius.all(Radius.circular(AppRadius.card))
        : BorderRadius.horizontal(
            left: widget.isFirst ? outer : inner,
            right: widget.isLast ? outer : inner,
          );
  }

  Color _targetColor(ColorScheme colors) => widget.isOn && widget.onTap == null
      ? colors.onSurface.withValues(alpha: 0.12)
      : widget.isOn
      ? widget.onColor ?? colors.primary
      : widget.offColor ?? colors.surfaceContainerHigh;

  /// The shape, which springs past its end a little.
  BorderRadius get radius {
    final value = AppMotion.expressive.transform(_controller.value);
    final shape = _radius.transform(value)!;
    Radius clamp(Radius r) => Radius.circular(r.x.clamp(0, 99));
    return BorderRadius.only(
      topLeft: clamp(shape.topLeft),
      topRight: clamp(shape.topRight),
      bottomLeft: clamp(shape.bottomLeft),
      bottomRight: clamp(shape.bottomRight),
    );
  }

  /// The color, which reaches its end sooner and never overshoots.
  Color get color {
    final share =
        AppMotion.fadeDuration.inMilliseconds /
        AppMotion.expressiveDuration.inMilliseconds;
    return _color.transform(
      AppMotion.fade.transform((_controller.value / share).clamp(0, 1)),
    )!;
  }

  /// Starts from where it is now towards the shape and color of [isOn].
  void _aim(BorderRadius radius, Color color) {
    if (_radius.end == null) {
      _radius
        ..begin = radius
        ..end = radius;
      _color
        ..begin = color
        ..end = color;
      _controller.value = 1;
      return;
    }
    if (_radius.end == radius && _color.end == color) return;
    _radius
      ..begin = this.radius
      ..end = radius;
    _color
      ..begin = this.color
      ..end = color;
    _controller
      ..duration = AppMotion.of(context, AppMotion.expressiveDuration)
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final widget = this.widget;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    _aim(_targetRadius, _targetColor(colors));
    final onTap = widget.onTap;
    final isOn = widget.isOn;
    final foreground = onTap == null
        ? colors.onSurface.withValues(alpha: 0.38)
        : isOn
        ? widget.onForeground ?? colors.onPrimary
        : widget.offForeground ?? colors.onSurfaceVariant;
    final label = widget.label;
    final icon = widget.icon;
    final stacked = widget.stacked;
    final isChoice = widget.isChoice;
    final isButton = widget.isButton;
    final horizontalPadding = widget.horizontalPadding;
    // Shrinks rather than cutting off at large text sizes.
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        style: theme.textTheme.labelLarge?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Semantics(
      button: true,
      toggled: isChoice || isButton ? null : isOn,
      selected: isChoice ? isOn : null,
      inMutuallyExclusiveGroup: isChoice,
      enabled: onTap != null,
      child: RepaintBoundary(
        child: ClipRRect(
          clipper: _ToggleClipper(this),
          child: CustomPaint(
            painter: _TogglePainter(this),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onTap();
                      },
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: AppSpacing.of(context).cover(48),
                  ),
                  child: SpacedPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: stacked ? 12 : 8,
                    ),
                    child: stacked
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 4,
                            children: [
                              if (icon != null)
                                Icon(icon, size: 24, color: foreground),
                              text,
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 6,
                            children: [
                              if (icon != null)
                                Icon(icon, size: 20, color: foreground),
                              Flexible(child: text),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleClipper extends CustomClipper<RRect> {
  _ToggleClipper(this.state) : super(reclip: state._controller);

  final _ConnectedToggleState state;

  @override
  RRect getClip(Size size) => state.radius.toRRect(Offset.zero & size);

  @override
  bool shouldReclip(_ToggleClipper oldClipper) => oldClipper.state != state;
}

class _TogglePainter extends CustomPainter {
  _TogglePainter(this.state) : super(repaint: state._controller);

  final _ConnectedToggleState state;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = state.color);

  @override
  bool shouldRepaint(_TogglePainter oldDelegate) => true;
}
