import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.count,
    this.badge,
    this.onViewAll,
    this.isExpanded,
  });

  final String title;
  final int? count;
  final String? badge;
  final VoidCallback? onViewAll;
  final bool? isExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Row(
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (count != null || badge != null) ...[
          const SizedBox(width: 8),
          Text(
            badge ?? "$count",
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (onViewAll != null) ...[
          const Spacer(),
          const SizedBox(width: 8),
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
