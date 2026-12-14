import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.count,
    this.badge,
    this.subtitle,
    this.onViewAll,
    this.isExpanded,
  });

  final String title;
  final int? count;
  final String? badge;
  final String? subtitle;
  final VoidCallback? onViewAll;
  final bool? isExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle case final subtitle?)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (count != null || badge != null) ...[
                const HGap(8),
                CountBadge(badge ?? "$count"),
              ],
            ],
          ),
        ),
        if (onViewAll != null) ...[
          const HGap(8),
          AnimatedRotation(
            turns: isExpanded ?? false ? 0.5 : 0,
            duration: AppMotion.of(context, AppMotion.standardDuration),
            curve: AppMotion.standard,
            child: Icon(
              isExpanded == null ? Icons.chevron_right : Icons.expand_more,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ],
    );

    if (onViewAll != null) {
      return InkWell(
        onTap: onViewAll,
        borderRadius: BorderRadius.circular(AppRadius.inner),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: row,
        ),
      );
    }

    return row;
  }
}

/// A number beside a title.
class CountBadge extends StatelessWidget {
  const CountBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.secondaryContainer,
        shape: const StadiumBorder(),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 30),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSecondaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
