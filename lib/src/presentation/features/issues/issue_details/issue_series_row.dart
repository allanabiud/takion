import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";

/// A link to the issue's series, marked when the user is subscribed to it.
class IssueSeriesRow extends StatelessWidget {
  const IssueSeriesRow({
    super.key,
    required this.series,
    required this.isSubscribed,
    required this.onOpen,
  });

  final IssueDetailsSeries series;
  final bool isSubscribed;

  /// Null while the issue is loading.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;
    final year = series.yearBegan;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  year == null || year <= 0
                      ? series.name
                      : "${series.name} ($year)",
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: color),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: color),
            if (isSubscribed) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: "Subscribed",
                child: Icon(Icons.notifications_active, size: 16, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
