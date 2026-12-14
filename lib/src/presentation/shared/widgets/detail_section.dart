import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/detail_header.dart";
import "package:takion/src/presentation/shared/widgets/entity_card.dart";
import "package:takion/src/presentation/shared/widgets/person_card.dart";
import "package:takion/src/presentation/shared/widgets/text_block.dart";
import "package:takion/src/presentation/shared/widgets/titled_section.dart";

/// A sliver holding one section of a details sheet, spaced like all the others.
class DetailSection extends StatelessWidget {
  const DetailSection({super.key, required this.child, this.fullWidth = false});

  final Widget child;

  /// For content that sets its own margins, such as [DetailCardStrip].
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final margin = fullWidth ? 0.0 : DetailLayout.margin;
    return SliverSpacedPadding(
      padding: EdgeInsets.fromLTRB(margin, DetailLayout.sectionGap, margin, 0),
      sliver: SliverToBoxAdapter(child: child),
    );
  }
}

/// A titled row of cards that scrolls to the edges of the screen.
class DetailCardStrip extends StatelessWidget {
  const DetailCardStrip({
    super.key,
    required this.title,
    this.count,
    this.onViewAll,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.spacing = 8,
    this.inset = 0,
  });

  final String title;
  final int? count;
  final VoidCallback? onViewAll;

  /// How tall the tallest card is. Take it from the card's `heightFor`, as a
  /// fixed height leaves a gap below cards with short names.
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;

  /// The empty space at the sides of each card's picture, taken off the margin
  /// so that the first picture lines up with the title.
  final double inset;

  @override
  Widget build(BuildContext context) {
    return TitledSection(
      title: title,
      count: count,
      onViewAll: onViewAll,
      headerMargin: DetailLayout.margin,
      child: SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(
            horizontal:
                AppSpacing.of(context).size(DetailLayout.margin) - inset,
          ),
          itemCount: itemCount,
          separatorBuilder: (_, _) => HGap(spacing),
          itemBuilder: itemBuilder,
        ),
      ),
    );
  }
}

enum DetailPeople { creators, characters }

/// A [DetailCardStrip] of creators or characters.
class DetailPeopleStrip extends StatelessWidget {
  const DetailPeopleStrip({
    super.key,
    required this.kind,
    required this.people,
  });

  final DetailPeople kind;

  /// What each one did goes above the name.
  final List<({int? id, String name, String? role})> people;

  static const double _width = 95;

  @override
  Widget build(BuildContext context) {
    final isCreators = kind == DetailPeople.creators;
    String nameOf(({int? id, String name, String? role}) person) {
      final name = person.name.trim();
      if (name.isNotEmpty) return name;
      return isCreators ? "Unknown creator" : "Unknown character";
    }

    return DetailCardStrip(
      title: isCreators ? "Creators" : "Characters",
      height: PersonCard.heightFor(
        context,
        names: people.map(nameOf),
        subtitles: people.map((person) => person.role ?? ""),
        width: _width,
      ),
      inset: (_width - 80) / 2,
      itemCount: people.length,
      itemBuilder: (context, index) {
        final person = people[index];
        return PersonCard(
          creatorId: isCreators ? person.id : null,
          characterId: isCreators ? null : person.id,
          name: nameOf(person),
          subtitle: person.role,
          width: _width,
        );
      },
    );
  }
}

/// A [DetailCardStrip] of teams, arcs, universes and the like.
class DetailEntityStrip extends StatelessWidget {
  const DetailEntityStrip({
    super.key,
    required this.title,
    required this.entityType,
    required this.items,
    required this.onOpen,
  });

  final String title;
  final String entityType;
  final List<({int id, String name})> items;
  final ValueChanged<int> onOpen;

  static const double _width = 95;
  static const double _imageHeight = 126;

  @override
  Widget build(BuildContext context) {
    final names = textBlockHeight(
      context,
      items.map((item) => item.name),
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      width: _width - 8,
      maxLines: 2,
    );
    return DetailCardStrip(
      title: title,
      height: 4 + _imageHeight + 6 + math.max(16, names) + 4,
      inset: (_width - 84) / 2,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final name = item.name.trim();
        return EntityCard(
          entityType: entityType,
          entityId: item.id,
          name: name.isEmpty ? "Unknown" : name,
          width: _width,
          imageWidth: 84,
          imageHeight: _imageHeight,
          fit: BoxFit.cover,
          onTap: () => onOpen(item.id),
        );
      },
    );
  }
}
