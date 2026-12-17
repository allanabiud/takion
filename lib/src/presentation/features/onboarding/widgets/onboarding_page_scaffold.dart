import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// The layout of the welcome pages: a picture that takes the space that is
/// left, the title, the page's own content and the buttons at the bottom. It
/// scrolls when there is not enough room.
class OnboardingPageScaffold extends StatelessWidget {
  const OnboardingPageScaffold({
    super.key,
    this.hero,
    this.wall,
    this.logo,
    required this.title,
    this.subtitle,
    this.content,
    required this.actions,
    this.hasProgress = true,
  }) : assert(hero == null || wall == null),
       assert(wall == null || !hasProgress);

  /// Shown in a panel above the title.
  final Widget? hero;

  /// In place of [hero], reaching up to the edges of the screen.
  final Widget? wall;

  /// Above the title, at its start, over the bottom of [wall] or [hero].
  final Widget? logo;
  final InlineSpan title;
  final String? subtitle;
  final Widget? content;
  final Widget actions;

  /// Whether the progress bar is above the page.
  final bool hasProgress;

  static const double _maxWidth = 600;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safe = MediaQuery.paddingOf(context);
    final top =
        safe.top + (hasProgress ? OnboardingProgressBar.heightOf(context) : 8);

    final text = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: _ArriveOnce(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Takes no room: it sits on the fade at the bottom of the
              // picture, which stays where it is without it.
              if (logo case final logo?)
                SizedBox(
                  height: 0,
                  child: OverflowBox(
                    minWidth: 0,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    alignment: AlignmentDirectional.bottomStart,
                    child: SpacedPadding(
                      padding: const EdgeInsets.only(left: 24),
                      child: logo,
                    ),
                  ),
                ),
              SpacedPadding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  wall == null && hero == null ? 4 : 20,
                  24,
                  0,
                ),
                child: Semantics(
                  header: true,
                  // Large already, and long words would be broken up.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.5,
                    child: Text.rich(
                      title,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              if (subtitle case final subtitle?)
                SpacedPadding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Text(
                    subtitle,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (content case final content?) ...[const VGap(20), content],
            ],
          ),
        ),
      ),
    );

    return Column(
      children: [
        Expanded(
          child: hero == null && wall == null
              ? SingleChildScrollView(
                  padding: EdgeInsets.only(top: top),
                  child: text,
                )
              : CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        children: [
                          Expanded(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: wall == null ? top + 120 : 280,
                              ),
                              child:
                                  wall ??
                                  Padding(
                                    padding: EdgeInsets.only(top: top),
                                    child: _HeroPanel(child: hero!),
                                  ),
                            ),
                          ),
                          text,
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        Padding(
          padding:
              context.spaced(const EdgeInsets.fromLTRB(16, 16, 16, 20)) +
              EdgeInsets.only(bottom: safe.bottom),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: actions,
          ),
        ),
      ],
    );
  }
}

/// Comes up a little as the page opens.
class _ArriveOnce extends StatelessWidget {
  const _ArriveOnce({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.of(context, AppMotion.expressiveDuration),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(
        offset: Offset(0, 16 * (1 - value)),
        child: child,
      ),
    ),
    child: child,
  );
}

/// The panel behind a page's picture, with the star from the logo on it.
class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: OnboardingPageScaffold._maxWidth,
          maxHeight: 410,
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: ColoredBox(
              color: colors.surfaceContainer,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: OverflowBox(
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: 360,
                      maxHeight: 360,
                      child: ExcludeSemantics(
                        child: OnboardingStar(
                          size: 360,
                          color: colors.surfaceContainerHigh,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: FittedBox(fit: BoxFit.scaleDown, child: child),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The star from the logo.
class OnboardingStar extends StatelessWidget {
  const OnboardingStar({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    "assets/branding/takion_logo.svg",
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// The app's icon: its star on a rounded square, in the theme's colors.
class OnboardingAppIcon extends StatelessWidget {
  const OnboardingAppIcon({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: "Takion",
      image: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: OnboardingStar(
          size: size * 0.62,
          color: colors.onPrimaryContainer,
        ),
      ),
    );
  }
}

/// A large picture for a panel: an icon or the star in a rounded square.
class OnboardingBadge extends StatelessWidget {
  const OnboardingBadge({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.8, end: 1),
    duration: AppMotion.of(context, AppMotion.expressiveDuration),
    curve: AppMotion.expressive,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: Container(
      width: 148,
      height: 148,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(52),
      ),
      child: child,
    ),
  );
}

/// The button of a page, with one to go back beside it.
class OnboardingActions extends StatelessWidget {
  const OnboardingActions({
    super.key,
    required this.label,
    required this.onPressed,
    this.onBack,
    this.isBusy = false,
    this.isLocked = false,
    this.isQuiet = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Null where there is no page before.
  final VoidCallback? onBack;

  /// Shows that it is working. Nothing can be tapped until it is done.
  final bool isBusy;

  /// While something else on the page is working.
  final bool isLocked;

  /// For a button that is not what most people should do.
  final bool isQuiet;

  static const _outer = Radius.circular(AppRadius.card);
  static const _inner = Radius.circular(AppRadius.inner);

  static ButtonStyle _style(BorderRadius corners) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 56)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: corners),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final style = _style(
      BorderRadius.horizontal(
        left: onBack == null ? _outer : _inner,
        right: _outer,
      ),
    );
    final child = isBusy ? const StarLoader.small(size: 24) : Text(label);
    final action = isBusy || isLocked ? null : onPressed;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onBack != null) ...[
            Tooltip(
              message: "Back",
              child: FilledButton.tonal(
                onPressed: isBusy || isLocked ? null : onBack,
                style: _style(
                  const BorderRadius.horizontal(left: _outer, right: _inner),
                ),
                child: const Icon(Icons.arrow_back, semanticLabel: "Back"),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: isQuiet
                ? FilledButton.tonal(
                    onPressed: action,
                    style: style,
                    child: child,
                  )
                : FilledButton(onPressed: action, style: style, child: child),
          ),
        ],
      ),
    );
  }
}

/// An icon on a colored square.
class OnboardingIcon extends StatelessWidget {
  const OnboardingIcon(
    this.icon, {
    super.key,
    this.color,
    this.foreground,
    this.isBusy = false,
  });

  final IconData icon;
  final Color? color;
  final Color? foreground;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = this.foreground ?? colors.onSecondaryContainer;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? colors.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.cover),
      ),
      child: isBusy
          ? StarLoader.small(size: 24, color: foreground)
          : Icon(icon, size: 24, color: foreground),
    );
  }
}

/// A row of a group on a welcome page.
class OnboardingRow extends StatelessWidget {
  const OnboardingRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.below,
    this.trailing,
    this.onTap,
    required this.isFirst,
    required this.isLast,
  });

  final Widget leading;
  final String title;
  final String? subtitle;

  /// Shown under the title.
  final Widget? below;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GroupedSurface(
      isFirst: isFirst,
      isLast: isLast,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppSpacing.of(context).cover(68),
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          // Keeps words whole beside a button or a number.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Row(
              children: [
                leading,
                const HGap(14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle case final subtitle?)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ?below,
                    ],
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const HGap(12),
                  trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How far the user is in the steps between the first and the last page. The
/// current step is longer than the others.
class OnboardingProgressBar extends StatelessWidget {
  const OnboardingProgressBar({super.key, required this.step});

  /// Counted from 0.
  final int step;

  static const count = 3;
  static const double _line = 8;
  static const double _padding = 10;

  /// With the space around it, but without the status bar.
  static double heightOf(BuildContext context) =>
      _line + 2 * _padding + AppSpacing.of(context).size(8) * 2;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: "Step ${step + 1} of $count",
      child: SpacedPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: _padding,
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: step.toDouble()),
            duration: AppMotion.of(context, AppMotion.expressiveDuration),
            curve: Curves.easeOutCubic,
            builder: (context, page, _) => Row(
              spacing: 4,
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    flex: (100 + 140 * (1 - (page - i).abs()).clamp(0.0, 1.0))
                        .round(),
                    child: Container(
                      height: _line,
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          colors.outline.withValues(alpha: 0.5),
                          colors.primary,
                          (page - i + 1).clamp(0.0, 1.0),
                        ),
                        borderRadius: BorderRadius.circular(_line / 2),
                      ),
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
