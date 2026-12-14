import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// One row of a settings group: an icon, what it does, and a control or value
/// at the end.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.below,
    this.onTap,
    this.isBusy = false,
    this.isDestructive = false,
    this.iconColor,
  });

  final IconData? icon;

  /// In place of [icon].
  final Widget? leading;
  final String title;
  final String? subtitle;

  /// In place of [subtitle], for one with its own colors.
  final Widget? subtitleWidget;
  final Widget? trailing;

  /// Choices or buttons that need the full width.
  final Widget? below;
  final VoidCallback? onTap;

  /// Shows that it is working, and cannot be tapped again.
  final bool isBusy;
  final bool isDestructive;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = iconColor ?? (isDestructive ? colors.error : colors.primary);

    return InkWell(
      onTap: isBusy ? null : onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppSpacing.of(context).cover(64),
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (isBusy || leading == null)
                    SizedBox.square(
                      dimension: 24,
                      child: isBusy
                          ? const StarLoader()
                          : Icon(icon, color: color),
                    )
                  else
                    leading!,
                  const HGap(16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: isDestructive ? colors.error : null,
                          ),
                        ),
                        if (subtitleWidget != null || subtitle != null)
                          DefaultTextStyle.merge(
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                            child: subtitleWidget ?? Text(subtitle!),
                          ),
                      ],
                    ),
                  ),
                  if (trailing case final trailing?) ...[
                    const HGap(12),
                    trailing,
                  ],
                ],
              ),
              if (below case final below?) ...[const VGap(12), below],
            ],
          ),
        ),
      ),
    );
  }
}

/// A [SettingsRow] that is on or off. The whole row can be tapped.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;

  /// In place of [icon].
  final Widget? leading;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SettingsRow(
      icon: icon,
      leading: leading,
      title: title,
      subtitle: subtitle,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    ),
  );
}

/// A value at the end of a [SettingsRow].
class SettingsValue extends StatelessWidget {
  const SettingsValue(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.primary,
      ),
    );
  }
}
