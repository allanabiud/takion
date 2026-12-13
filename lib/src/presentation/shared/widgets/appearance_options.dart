import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/accent_colors.dart";
import "package:takion/src/core/theme/app_accent.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/providers/appearance_provider.dart";
import "package:takion/src/presentation/providers/theme_provider.dart";
import "package:takion/src/presentation/shared/widgets/connected_button_group.dart";
import "package:takion/src/presentation/shared/widgets/settings_row.dart";

/// The theme mode, color and pure black choices, shared by Settings and the
/// welcome screens.
class AppearanceOptions extends ConsumerWidget {
  const AppearanceOptions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(themeProvider).value ??
        const ThemeSettings(
          themeMode: ThemeMode.system,
          darkIsTrueBlack: false,
        );
    final wallpaper = ref.watch(wallpaperColorsProvider).value;
    final saved = ref.watch(accentProvider).value ?? AppAccent.green;
    final selected = saved == AppAccent.wallpaper && wallpaper == null
        ? AppAccent.green
        : saved;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Label("Theme"),
        ConnectedButtonGroup(
          buttons: const [
            ConnectedButton(
              value: ThemeMode.system,
              label: "Auto",
              icon: Icons.brightness_auto_outlined,
            ),
            ConnectedButton(
              value: ThemeMode.light,
              label: "Light",
              icon: Icons.light_mode_outlined,
            ),
            ConnectedButton(
              value: ThemeMode.dark,
              label: "Dark",
              icon: Icons.dark_mode_outlined,
            ),
          ],
          selected: settings.themeMode,
          onSelected: ref.read(themeProvider.notifier).setThemeMode,
        ),
        const VGap(24),
        const _Label("Spacing"),
        ConnectedButtonGroup(
          buttons: const [
            ConnectedButton(
              value: false,
              label: "Comfortable",
              icon: Icons.view_agenda_outlined,
            ),
            ConnectedButton(
              value: true,
              label: "Compact",
              icon: Icons.view_headline,
            ),
          ],
          selected: settings.compactSpacing,
          onSelected: ref.read(themeProvider.notifier).setCompactSpacing,
        ),
        const VGap(24),
        const _Label("Color"),
        _Group(
          padding: context.spaced(
            const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
              final columns = (constraints.maxWidth / (68 * scale))
                  .floor()
                  // Twelve colors fill each row with up to four.
                  .clamp(2, 4);
              return Wrap(
                runSpacing: 4,
                children: [
                  for (final accent in AppAccent.values)
                    if (accent != AppAccent.wallpaper || wallpaper != null)
                      SizedBox(
                        width: constraints.maxWidth / columns,
                        child: _AccentOption(
                          accent: accent,
                          colors: accent == AppAccent.wallpaper
                              ? wallpaper!
                              : accent.colors,
                          selected: accent == selected,
                          onTap: () => ref
                              .read(accentProvider.notifier)
                              .setAccent(accent),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
        const VGap(24),
        const _Label("Dark mode"),
        _Group(
          child: SettingsSwitchRow(
            icon: Icons.dark_mode_outlined,
            title: "Pure black",
            subtitle: "Use a black background in dark mode",
            value: settings.darkIsTrueBlack,
            onChanged: ref.read(themeProvider.notifier).setDarkIsTrueBlack,
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SpacedPadding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppRadius.group),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class _AccentOption extends StatelessWidget {
  const _AccentOption({
    required this.accent,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final AppAccent accent;
  final AccentColors colors;
  final bool selected;
  final VoidCallback onTap;

  static const _size = 48.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = colors.scheme(theme.brightness);
    final still = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.cover),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: selected ? 1 : 0),
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                // The chosen color turns from a circle into a rounded square.
                builder: (context, t, child) => DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: _radius(t),
                      side: selected
                          ? BorderSide(
                              color: theme.colorScheme.onSurface,
                              width: 3,
                            )
                          : BorderSide.none,
                    ),
                  ),
                  child: ClipRRect(borderRadius: _radius(t), child: child),
                ),
                child: SizedBox.square(
                  dimension: _size,
                  child: CustomPaint(
                    painter: _SwatchPainter(
                      main: preview.primaryContainer,
                      light: preview.primary,
                      side: preview.tertiary,
                    ),
                    child: selected
                        ? Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check,
                                size: 22,
                                color: theme.colorScheme.surface,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const VGap(6),
              Text(
                accent.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : null,
                  color: selected
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static BorderRadius _radius(double t) =>
      BorderRadius.circular(_size / 2 - (_size / 2 - 14) * t.clamp(0, 1.2));
}

/// The accent's fill on top, and its two lighter colors below.
class _SwatchPainter extends CustomPainter {
  const _SwatchPainter({
    required this.main,
    required this.light,
    required this.side,
  });

  final Color main;
  final Color light;
  final Color side;

  @override
  void paint(Canvas canvas, Size size) {
    final half = Size(size.width / 2, size.height / 2);
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = main)
      ..drawRect(Offset(0, half.height) & half, Paint()..color = light)
      ..drawRect(Offset(half.width, half.height) & half, Paint()..color = side);
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.main != main || old.light != light || old.side != side;
}
