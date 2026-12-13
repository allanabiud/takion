import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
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
    return IntrinsicHeight(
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
    );
  }
}

/// One button of a connected group. On its own, it can be switched on and off.
class ConnectedToggle extends StatelessWidget {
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
  final Color? onColor;
  final Color? onForeground;
  final Color? offColor;
  final Color? offForeground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = onTap == null
        ? colors.onSurface.withValues(alpha: 0.38)
        : isOn
        ? onForeground ?? colors.onPrimary
        : offForeground ?? colors.onSurfaceVariant;
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    final radius = isOn
        ? const BorderRadius.all(Radius.circular(AppRadius.card))
        : BorderRadius.horizontal(
            left: isFirst ? outer : inner,
            right: isLast ? outer : inner,
          );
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
      child: TweenAnimationBuilder<BorderRadius?>(
        tween: BorderRadiusTween(end: radius),
        duration: AppMotion.of(context, AppMotion.expressiveDuration),
        curve: AppMotion.expressive,
        builder: (context, shape, child) => Material(
          color: isOn && onTap == null
              ? colors.onSurface.withValues(alpha: 0.12)
              : isOn
              ? onColor ?? colors.primary
              : offColor ?? colors.surfaceContainerHigh,
          // The spring can overshoot below zero.
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(shape!.topLeft.x.clamp(0, 99)),
            bottomLeft: Radius.circular(shape.bottomLeft.x.clamp(0, 99)),
            topRight: Radius.circular(shape.topRight.x.clamp(0, 99)),
            bottomRight: Radius.circular(shape.bottomRight.x.clamp(0, 99)),
          ),
          clipBehavior: Clip.antiAlias,
          animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
          child: child,
        ),
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 8,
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
    );
  }
}
