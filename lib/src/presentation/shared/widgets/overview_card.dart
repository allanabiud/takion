import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/wavy_progress.dart";

/// One number at the top of a tab, and the page it opens.
class OverviewItem {
  const OverviewItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;

  /// The name of the page it opens.
  final String label;

  /// Nothing while it is being counted.
  final int? value;
  final VoidCallback onTap;
}

/// The block at the top of a tab. Every part of it shows a number and opens
/// the page that number is about.
class OverviewCard extends StatelessWidget {
  const OverviewCard({
    super.key,
    required this.main,
    required this.caption,
    required this.parts,
    this.footer,
  });

  /// What the tab is about, in the accent color.
  final OverviewItem main;

  /// Says what [main] counts.
  final String caption;

  /// Two smaller numbers below it.
  final List<OverviewItem> parts;
  final OverviewProgress? footer;

  @override
  Widget build(BuildContext context) {
    const inner = Radius.circular(AppRadius.inner);
    const outer = Radius.circular(AppRadius.card);
    final bottom = footer == null ? outer : inner;
    final isLargeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: GroupedSurface.gap,
        children: [
          _MainTile(item: main, caption: caption),
          if (isLargeText)
            for (final (i, part) in parts.indexed)
              _PartTile(
                item: part,
                radius: BorderRadius.vertical(
                  top: inner,
                  bottom: i == parts.length - 1 ? bottom : inner,
                ),
              )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: GroupedSurface.gap,
                children: [
                  for (final (i, part) in parts.indexed)
                    Expanded(
                      child: _PartTile(
                        item: part,
                        radius: BorderRadius.only(
                          topLeft: inner,
                          topRight: inner,
                          bottomLeft: i == 0 ? bottom : inner,
                          bottomRight: i == parts.length - 1 ? bottom : inner,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ?footer,
        ],
      ),
    );
  }
}

class _MainTile extends StatelessWidget {
  const _MainTile({required this.item, required this.caption});

  final OverviewItem item;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = colors.onPrimaryContainer;

    return Semantics(
      button: true,
      child: Material(
        color: colors.primaryContainer,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
          bottom: Radius.circular(AppRadius.inner),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: item.onTap,
          child: Stack(
            children: [
              Positioned(
                right: -36,
                bottom: -56,
                child: ExcludeSemantics(
                  child: SvgPicture.asset(
                    "assets/branding/takion_logo.svg",
                    width: 190,
                    height: 190,
                    colorFilter: ColorFilter.mode(
                      ink.withValues(alpha: 0.1),
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 10,
                      children: [
                        Icon(item.icon, size: 24, color: ink),
                        Expanded(
                          child: Text(
                            item.label,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: ink,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.arrow_forward,
                              size: 22,
                              color: colors.primaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.value?.toString() ?? "–",
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: ink,
                      ),
                    ),
                    Text(
                      caption,
                      style: theme.textTheme.bodyLarge?.copyWith(color: ink),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartTile extends StatelessWidget {
  const _PartTile({required this.item, required this.radius});

  final OverviewItem item;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      button: true,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Icon(item.icon, size: 20, color: colors.primary),
                    Expanded(
                      child: Text(
                        item.label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.value?.toString() ?? "–",
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The last part of an [OverviewCard]: how far along something is.
class OverviewProgress extends StatelessWidget {
  const OverviewProgress({
    super.key,
    required this.label,
    required this.caption,
    required this.value,
    required this.onTap,
  });

  /// The name of the page it opens.
  final String label;
  final String caption;

  /// From 0 to 1.
  final double value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      button: true,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.inner),
          bottom: Radius.circular(AppRadius.card),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.bar_chart_rounded,
                      size: 20,
                      color: colors.primary,
                    ),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: label,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                          children: [
                            TextSpan(
                              text: "   $caption",
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: WavyProgress(value: value, semanticsLabel: caption),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
