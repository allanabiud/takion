import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";

/// The issue's series, with a button to subscribe. Metron pulls whole series,
/// so this is where an issue's pulls are controlled.
class IssueSeriesRow extends StatefulWidget {
  const IssueSeriesRow({
    super.key,
    required this.series,
    required this.isSubscribed,
    required this.onOpen,
    required this.onToggleSubscription,
  });

  final IssueDetailsSeries series;
  final bool isSubscribed;

  /// Null while the issue is loading, like [onToggleSubscription].
  final VoidCallback? onOpen;
  final Future<void> Function()? onToggleSubscription;

  @override
  State<IssueSeriesRow> createState() => _IssueSeriesRowState();
}

class _IssueSeriesRowState extends State<IssueSeriesRow> {
  bool _isUpdating = false;

  Future<void> _toggle() async {
    HapticFeedback.lightImpact();
    setState(() => _isUpdating = true);
    try {
      await widget.onToggleSubscription!();
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final year = widget.series.yearBegan;
    final isSubscribed = widget.isSubscribed;

    final name = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: widget.onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                year == null
                    ? widget.series.name
                    : "${widget.series.name} ($year)",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: colors.primary),
          ],
        ),
      ),
    );

    final button = FilledButton.icon(
      style: FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: isSubscribed
            ? colors.primaryContainer
            : colors.surfaceContainerHigh,
        foregroundColor: isSubscribed
            ? colors.onPrimaryContainer
            : colors.onSurfaceVariant,
      ),
      onPressed: _isUpdating || widget.onToggleSubscription == null
          ? null
          : _toggle,
      icon: Icon(
        isSubscribed
            ? Icons.notifications_active
            : Icons.notifications_outlined,
        size: 18,
      ),
      label: Text(isSubscribed ? "Subscribed" : "Subscribe"),
    );

    // Large text leaves too little room for the name beside the button.
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [name, button],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: name),
        ),
        const SizedBox(width: 8),
        button,
      ],
    );
  }
}
