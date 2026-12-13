import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/connected_button_group.dart";
import "package:takion/src/presentation/shared/widgets/wavy_progress.dart";

typedef SummaryAction = ({IconData icon, String label, VoidCallback onTap});

/// The card at the top of a tab: one headline in the accent color and the two
/// places people go most.
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.primary,
    required this.secondary,
    this.progress,
  });

  final String title;
  final String subtitle;
  final double? progress;
  final SummaryAction primary;
  final SummaryAction secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = colors.onPrimaryContainer;

    Widget button(SummaryAction action, {required bool isPrimary}) => Expanded(
      child: ConnectedToggle(
        label: action.label,
        icon: action.icon,
        isOn: isPrimary,
        isFirst: isPrimary,
        isLast: !isPrimary,
        isButton: true,
        offColor: color.withValues(alpha: 0.16),
        offForeground: color,
        onColor: color,
        onForeground: colors.primaryContainer,
        onTap: action.onTap,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              top: -28,
              right: -28,
              child: ExcludeSemantics(
                child: SvgPicture.asset(
                  "assets/branding/takion_logo.svg",
                  width: 160,
                  height: 160,
                  colorFilter: ColorFilter.mode(
                    color.withValues(alpha: 0.1),
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyLarge?.copyWith(color: color),
                  ),
                  if (progress case final value?) ...[
                    const SizedBox(height: 12),
                    WavyProgress(
                      value: value,
                      color: color,
                      trackColor: color.withValues(alpha: 0.3),
                    ),
                  ],
                  const SizedBox(height: 16),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 3,
                      children: [
                        button(primary, isPrimary: true),
                        button(secondary, isPrimary: false),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
