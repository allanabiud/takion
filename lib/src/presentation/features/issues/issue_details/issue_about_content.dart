import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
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

  Widget _buildStoriesSection(BuildContext context) {
    final stories = _storyNames();

    if (stories.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: "Stories"),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: stories
              .map(
                (story) => Chip(
                  label: Text(
                    story,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildReprintsSection(BuildContext context) {
    final reprints = issue.reprints.where((reprint) => reprint.id > 0).toList();

    if (reprints.isEmpty) {
      return const SizedBox.shrink();
    }

    final isCollected = _isCollectedEdition(issue.series?.seriesType?.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: isCollected ? "Reprints" : "Reprinted in"),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: reprints.map((reprint) {
            final issueText = reprint.issue?.trim();
            final label = issueText != null && issueText.isNotEmpty
                ? issueText
                : "Issue ${reprint.id}";
            final chipWidth = MediaQuery.of(context).size.width - 48;
            return ConstrainedBox(
              constraints: BoxConstraints(maxWidth: chipWidth),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(AppRadius.smallCover),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.smallCover),
                    onTap: () {
                      context.pushRoute(IssueDetailsRoute(issueId: reprint.id));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.link,
                            size: 14,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildCreatorsSection() {
    final credits = List<IssueDetailsCredit>.from(issue.credits)
      ..sort((a, b) => _creditPriority(a).compareTo(_creditPriority(b)));

    return DetailCardStrip(
      title: "Creators",
      height: 148,
      itemCount: credits.length,
      itemBuilder: (context, index) {
        final credit = credits[index];
        final creator = credit.creator?.trim() ?? "";
        final roles = credit.roles
            .map((role) => role.name.trim())
            .where((name) => name.isNotEmpty)
            .toSet();
        return PersonCard(
          creatorId: credit.creatorId ?? (credit.id > 0 ? credit.id : null),
          name: creator.isEmpty ? "Unknown Creator" : creator,
          subtitle: roles.isEmpty ? null : roles.join(", "),
          width: 95,
        );
      },
    );
  }

  Widget _buildCharactersSection() {
    return DetailCardStrip(
      title: "Characters",
      height: 126,
      itemCount: issue.characters.length,
      itemBuilder: (context, index) {
        final character = issue.characters[index];
        final name = character.name.trim();
        return PersonCard(
          characterId: character.id,
          name: name.isEmpty ? "Unknown Character" : name,
          width: 95,
        );
      },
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

  Widget _buildImprintSection(BuildContext context) {
    final imprint = issue.imprint;
    if (imprint == null || imprint.name.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: "Imprint"),
        const SizedBox(height: 12),
        ImprintCard(imprintId: imprint.id, name: imprint.name),
      ],
    );
  }

  Widget _buildGenresSection(BuildContext context) {
    final genres = issue.series?.genres;
    if (genres == null || genres.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: "Genres"),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: genres
              .map(
                (genre) => Chip(
                  label: Text(
                    genre.name,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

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
          DetailSection(fullWidth: true, child: _buildCharactersSection()),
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
          DetailSection(child: _buildStoriesSection(context)),
        if (hasAdditionalInfo)
          DetailSection(child: _buildAdditionalInformationSection(context)),
        if (issue.reprints.any((reprint) => reprint.id > 0))
          DetailSection(child: _buildReprintsSection(context)),
        if (issue.imprint?.name.trim().isNotEmpty ?? false)
          DetailSection(child: _buildImprintSection(context)),
        if (issue.series?.genres.isNotEmpty ?? false)
          DetailSection(child: _buildGenresSection(context)),
        DetailSection(
          child: DatabaseIdsSection(
            metronId: issue.id,
            comicVineId: issue.cvId,
            gcdId: issue.gcdId,
            modifiedAt: issue.modified,
          ),
        ),
      ],
    );
  }
}
