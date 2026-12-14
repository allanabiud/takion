import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/presentation/shared/widgets/details_property_card.dart";

/// The numbers other comic databases know this page by. Tap one to copy it.
class DatabaseIdsSection extends StatelessWidget {
  const DatabaseIdsSection({
    super.key,
    required this.metronId,
    this.comicVineId,
    this.gcdId,
    this.modifiedAt,
  });

  final int metronId;
  final int? comicVineId;
  final int? gcdId;
  final DateTime? modifiedAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      for (final (label, id) in [
        ("Metron", metronId),
        ("Comic Vine", comicVineId),
        ("GCD", gcdId),
      ])
        if (id != null)
          DetailPropertyItem(label: label, value: "$id", isCopyable: true),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailsPropertyCard(
          title: "Database IDs",
          columns: items.length,
          items: items,
        ),
        if (modifiedAt case final date?)
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              "Last changed on Metron ${DateFormatter.comicDate(date)}",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
