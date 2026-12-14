import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.change,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  /// Difference from the period before. Hidden when null or zero.
  final num? change;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = theme.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final difference = change?.round() ?? 0;

    return SpacedPadding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(icon, color: color, size: 20),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: value.contains(RegExp(r"\d"))
                      ? AnimatedCounterText(text: value, style: valueStyle)
                      : Text(value, style: valueStyle),
                ),
              ),
              if (difference != 0) StatChange(difference),
            ],
          ),
        ],
      ),
    );
  }
}

/// More or fewer than in the period before.
class StatChange extends StatelessWidget {
  const StatChange(this.difference, {super.key});

  final int difference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    final amount = difference.abs();
    return Semantics(
      label: "$amount ${difference > 0 ? "more" : "fewer"} than before",
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            difference > 0 ? Icons.arrow_upward : Icons.arrow_downward,
            size: 14,
            color: color,
          ),
          Text(
            "$amount",
            style: theme.textTheme.labelLarge?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Lays out cards two to a row, as one connected group.
class StatCardGrid extends StatelessWidget {
  const StatCardGrid({super.key, required this.cards});

  final List<StatCard> cards;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainer;
    Widget tile(StatCard card, BorderRadius corners) => DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: corners),
      child: card,
    );
    return TileGroup(
      rows: [
        for (var i = 0; i < cards.length; i += 2)
          [
            (corners) => tile(cards[i], corners),
            if (i + 1 < cards.length) (corners) => tile(cards[i + 1], corners),
          ],
      ],
    );
  }
}
