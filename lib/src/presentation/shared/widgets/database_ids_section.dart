import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/presentation/shared/widgets/details_property_card.dart";

/// What a details page is about, which decides where its IDs lead.
enum DatabaseEntity {
  issue(comicVine: ("issue", 4000), gcd: "issue"),
  series(comicVine: ("volume", 4050), gcd: "series"),
  character(comicVine: ("character", 4005), gcd: "character"),
  creator(comicVine: ("person", 4040), gcd: "creator"),
  publisher(comicVine: ("publisher", 4010), gcd: "publisher"),
  // Comic Vine keeps imprints with publishers. The GCD splits them in ways
  // Metron's ID does not say, so it only links where the page is certain.
  imprint(comicVine: ("publisher", 4010)),
  team(comicVine: ("team", 4060), gcd: "group"),
  arc(comicVine: ("story-arc", 4045)),
  universe;

  const DatabaseEntity({this.comicVine, this.gcd});

  /// The path and type number of Comic Vine's pages.
  final (String, int)? comicVine;

  /// The path of the GCD's pages.
  final String? gcd;

  /// Comic Vine finds a page by its number, whatever the words before it.
  Uri? comicVineUri(int id) => switch (comicVine) {
    (final path, final type) => Uri.https(
      "comicvine.gamespot.com",
      "/$path/$type-$id/",
    ),
    null => null,
  };

  Uri? gcdUri(int id) =>
      gcd == null ? null : Uri.https("www.comics.org", "/$gcd/$id/");
}

/// The numbers other comic databases know this page by. Tap one to open its
/// page there, or hold it to copy the number.
class DatabaseIdsSection extends StatelessWidget {
  const DatabaseIdsSection({
    super.key,
    required this.entity,
    required this.metronId,
    this.metronUrl,
    this.comicVineId,
    this.gcdId,
    this.modifiedAt,
  });

  final DatabaseEntity entity;
  final int metronId;

  /// The page's address on Metron's site, as Metron sends it.
  final String? metronUrl;
  final int? comicVineId;
  final int? gcdId;
  final DateTime? modifiedAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metron = metronUrl?.trim();
    final items = [
      DetailPropertyItem(
        label: "Metron",
        value: "$metronId",
        isCopyable: true,
        link: metron == null || metron.isEmpty ? null : Uri.tryParse(metron),
      ),
      if (comicVineId case final id?)
        DetailPropertyItem(
          label: "Comic Vine",
          value: "$id",
          isCopyable: true,
          link: entity.comicVineUri(id),
        ),
      if (gcdId case final id?)
        DetailPropertyItem(
          label: "GCD",
          value: "$id",
          isCopyable: true,
          link: entity.gcdUri(id),
        ),
    ];
    final hasLinks = items.any((item) => item.link != null);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailsPropertyCard(
          title: "Database IDs",
          columns: items.length,
          items: items,
        ),
        if (hasLinks)
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text("Tap to open on the site, hold to copy.", style: quiet),
          ),
        if (modifiedAt case final date?)
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(4, 24, 4, 0),
            child: Text(
              "Last changed on Metron ${DateFormatter.comicDate(date)}",
              style: quiet?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
      ],
    );
  }
}
