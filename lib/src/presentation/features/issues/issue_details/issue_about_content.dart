import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

int _creditPriority(IssueDetailsCredit credit) {
  const primary = [
    "writer",
    "script",
    "artist",
    "penciler",
    "penciller",
    "colorist",
    "letterer",
    "inker",
    "cover",
  ];
  for (final role in credit.roles) {
    final name = role.name.trim().toLowerCase();
    for (var i = 0; i < primary.length; i++) {
      if (name.contains(primary[i])) return i;
    }
  }
  return primary.length;
}

/// The sections of an issue page below its header, as a sliver.
class IssueAboutContent extends StatelessWidget {
  const IssueAboutContent({super.key, required this.issue});

  final IssueDetails issue;

  static bool _isCollectedEdition(String? seriesType) {
    if (seriesType == null) return false;
    final lower = seriesType.toLowerCase();
    return lower.contains("trade paperback") ||
        lower.contains("tpb") ||
        lower.contains("hardcover") ||
        lower.contains("hc") ||
        lower.contains("omnibus") ||
        lower.contains("graphic novel") ||
        lower.contains("gn") ||
        lower.contains("compendium") ||
        lower.contains("digest") ||
        lower.contains("treasury");
  }

  List<String> _storyNames() {
    final names = <String>[];
    for (final name in issue.names) {
      final cleaned = name.trim();
      if (cleaned.isNotEmpty && !names.contains(cleaned)) {
        names.add(cleaned);
      }
    }
    return names;
  }

  Widget _buildStoriesSection() => TitledSection(
    title: "Stories",
    child: DetailRows(
      icon: Icons.auto_stories_outlined,
      rows: [for (final story in _storyNames()) (label: story, onTap: null)],
    ),
  );

  Widget _buildReprintsSection(BuildContext context) => TitledSection(
    title: _isCollectedEdition(issue.series?.seriesType?.name)
        ? "Reprints"
        : "Reprinted in",
    child: DetailRows(
      icon: Icons.menu_book_outlined,
      rows: [
        for (final reprint in issue.reprints)
          if (reprint.id > 0)
            (
              label: reprint.issue?.trim().isNotEmpty ?? false
                  ? reprint.issue!.trim()
                  : "Issue ${reprint.id}",
              onTap: () =>
                  context.pushRoute(IssueDetailsRoute(issueId: reprint.id)),
            ),
      ],
    ),
  );

  Widget _buildCreatorsSection() {
    final credits = List<IssueDetailsCredit>.from(issue.credits)
      ..sort((a, b) => _creditPriority(a).compareTo(_creditPriority(b)));

    return DetailPeopleStrip(
      kind: DetailPeople.creators,
      people: [
        for (final credit in credits)
          (
            id: credit.creatorId ?? (credit.id > 0 ? credit.id : null),
            name: credit.creator ?? "",
            role: credit.roles
                .map((role) => role.name.trim())
                .where((name) => name.isNotEmpty)
                .toSet()
                .join(", "),
          ),
      ],
    );
  }

  static List<({int id, String name})> _named(
    List<IssueDetailsParticipation> items,
  ) => [
    for (final item in items)
      if (item.id > 0 || item.name.trim().isNotEmpty)
        (id: item.id, name: item.name),
  ];

  Widget _buildAdditionalInformationSection(BuildContext context) {
    final pages = issue.page;
    final priceValue = issue.price?.trim();
    final currency = issue.priceCurrency?.trim();
    final rating = issue.rating?.name.trim();
    final seriesType = issue.series?.seriesType?.name;
    final distributorSku = issue.sku?.trim();
    final upc = issue.upc?.trim();
    final isbn = issue.isbn?.trim();
    String? currencySymbol(String? code) {
      switch (code?.toUpperCase()) {
        case "USD":
          return r"$";
        case "GBP":
          return "£";
        case "EUR":
          return "€";
        case "JPY":
          return "¥";
        case "CAD":
          return r"CA$";
        case "AUD":
          return r"A$";
        default:
          return r"$";
      }
    }

    String? formatDate(DateTime? date) =>
        date == null ? null : DateFormatter.comicDate(date);

    final price = priceValue != null && priceValue.isNotEmpty
        ? "${currencySymbol(currency)}$priceValue"
        : null;

    final isMature =
        rating != null &&
        RegExp(r"mature|18\+|explicit").hasMatch(rating.toLowerCase());

    final allItems = <DetailPropertyItem>[
      DetailPropertyItem(
        label: "Format",
        value: seriesType,
        icon: Icons.menu_book_outlined,
      ),
      DetailPropertyItem(
        label: "Rating",
        value: rating,
        icon: Icons.shield_outlined,
        tone: isMature ? DetailTone.warning : DetailTone.plain,
      ),
      DetailPropertyItem(
        label: "Cover price",
        value: price,
        icon: Icons.sell_outlined,
      ),
      DetailPropertyItem(
        label: "Pages",
        value: pages?.toString(),
        icon: Icons.description_outlined,
      ),
      DetailPropertyItem(
        label: "In stores",
        value: formatDate(issue.storeDate),
        icon: Icons.storefront_outlined,
      ),
      DetailPropertyItem(
        label: "Cover date",
        value: formatDate(issue.coverDate),
        icon: Icons.calendar_today_outlined,
      ),
      DetailPropertyItem(
        label: "Final order cutoff",
        value: formatDate(issue.focDate),
        icon: Icons.event_busy_outlined,
      ),
      DetailPropertyItem(
        label: "Volume",
        value: issue.series?.volume?.toString(),
        icon: Icons.collections_bookmark_outlined,
      ),
      DetailPropertyItem(
        label: "Other number",
        value: issue.altNumber,
        icon: Icons.tag,
      ),
      DetailPropertyItem(
        label: "Distributor SKU",
        value: distributorSku,
        icon: Icons.inventory_2_outlined,
        isCopyable: true,
        isWide: true,
      ),
      DetailPropertyItem(
        label: "UPC",
        value: upc,
        icon: LucideIcons.scanBarcode,
        isCopyable: true,
        isWide: true,
      ),
      DetailPropertyItem(
        label: "ISBN",
        value: isbn,
        icon: LucideIcons.scanBarcode,
        isCopyable: true,
        isWide: true,
      ),
    ];

    return DetailsPropertyCard(title: "Details", items: allItems);
  }

  Widget _buildImprintSection(IssueDetailsNamedRef imprint) => TitledSection(
    title: "Imprint",
    child: ImprintCard(imprintId: imprint.id, name: imprint.name),
  );

  @override
  Widget build(BuildContext context) {
    final description = issue.description?.trim() ?? "";
    final teams = _named(issue.teams);
    final universes = _named(issue.universes);
    final arcs = _named(issue.arcs);

    final sku = issue.sku?.trim();
    final upc = issue.upc?.trim();
    final isbn = issue.isbn?.trim();
    final hasAdditionalInfo =
        issue.series?.seriesType?.name != null ||
        (issue.altNumber?.trim().isNotEmpty ?? false) ||
        issue.series?.volume != null ||
        issue.page != null ||
        (issue.price?.trim().isNotEmpty ?? false) ||
        (issue.rating?.name.trim().isNotEmpty ?? false) ||
        (sku != null && sku.isNotEmpty) ||
        (upc != null && upc.isNotEmpty) ||
        (isbn != null && isbn.isNotEmpty) ||
        issue.focDate != null ||
        issue.coverDate != null ||
        issue.storeDate != null;

    return SliverMainAxisGroup(
      slivers: [
        if (description.isNotEmpty)
          DetailSection(child: ExpandableDescription(description: description)),
        if (issue.credits.isNotEmpty)
          DetailSection(fullWidth: true, child: _buildCreatorsSection()),
        if (_named(issue.characters).isNotEmpty)
          DetailSection(
            fullWidth: true,
            child: DetailPeopleStrip(
              kind: DetailPeople.characters,
              people: [
                for (final character in issue.characters)
                  (id: character.id, name: character.name, role: null),
              ],
            ),
          ),
        if (teams.isNotEmpty)
          DetailSection(
            fullWidth: true,
            child: DetailEntityStrip(
              title: "Teams",
              entityType: "team",
              items: teams,
              onOpen: (id) => context.pushRoute(TeamDetailsRoute(teamId: id)),
            ),
          ),
        if (universes.isNotEmpty)
          DetailSection(
            fullWidth: true,
            child: DetailEntityStrip(
              title: "Universes",
              entityType: "universe",
              items: universes,
              onOpen: (id) =>
                  context.pushRoute(UniverseDetailsRoute(universeId: id)),
            ),
          ),
        if (arcs.isNotEmpty)
          DetailSection(
            fullWidth: true,
            child: DetailEntityStrip(
              title: "Arcs",
              entityType: "arc",
              items: arcs,
              onOpen: (id) => context.pushRoute(ArcDetailsRoute(arcId: id)),
            ),
          ),
        if (_storyNames().isNotEmpty)
          DetailSection(child: _buildStoriesSection()),
        if (hasAdditionalInfo)
          DetailSection(child: _buildAdditionalInformationSection(context)),
        if (issue.reprints.any((reprint) => reprint.id > 0))
          DetailSection(child: _buildReprintsSection(context)),
        if (issue.imprint case final imprint?
            when imprint.name.trim().isNotEmpty)
          DetailSection(child: _buildImprintSection(imprint)),
        if (issue.series?.genres case final genres? when genres.isNotEmpty)
          DetailSection(
            child: TitledSection(
              title: "Genres",
              child: TagPills(labels: [for (final genre in genres) genre.name]),
            ),
          ),
        DetailSection(
          child: DatabaseIdsSection(
            entity: DatabaseEntity.issue,
            metronId: issue.id,
            metronUrl: issue.resourceUrl,
            comicVineId: issue.cvId,
            gcdId: issue.gcdId,
            modifiedAt: issue.modified,
          ),
        ),
      ],
    );
  }
}
