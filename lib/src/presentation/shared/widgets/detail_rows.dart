import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";

typedef DetailRow = ({String label, VoidCallback? onTap});

/// A list of names on a details screen, such as reprints. A long one is folded.
class DetailRows extends StatefulWidget {
  const DetailRows({super.key, required this.icon, required this.rows});

  final IconData icon;
  final List<DetailRow> rows;

  @override
  State<DetailRows> createState() => _DetailRowsState();
}

class _DetailRowsState extends State<DetailRows> {
  static const _foldedCount = 4;

  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final rows = widget.rows;
    // Folding away a single row would save nothing.
    final canFold = rows.length > _foldedCount + 1;
    final shown = canFold && !_isExpanded ? rows.take(_foldedCount) : rows;

    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.standardDuration),
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: Column(
        children: [
          for (final (i, row) in shown.indexed)
            GroupedSurface(
              horizontalMargin: 0,
              isFirst: i == 0,
              isLast: !canFold && i == rows.length - 1,
              onTap: row.onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: SpacedPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(widget.icon, size: 22, color: colors.primary),
                      const HGap(12),
                      Expanded(
                        child: Text(
                          row.label,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (row.onTap != null) ...[
                        const HGap(8),
                        Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (canFold)
            GroupedSurface(
              horizontalMargin: 0,
              isFirst: false,
              isLast: true,
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  child: Text(
                    _isExpanded ? "Show fewer" : "Show all ${rows.length}",
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
