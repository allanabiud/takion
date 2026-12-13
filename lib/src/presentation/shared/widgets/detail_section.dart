import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/detail_header.dart";
import "package:takion/src/presentation/shared/widgets/entity_card.dart";
import "package:takion/src/presentation/shared/widgets/section_header.dart";

/// A sliver holding one section of a details sheet, spaced like all the others.
class DetailSection extends StatelessWidget {
  const DetailSection({super.key, required this.child, this.fullWidth = false});

  final Widget child;

  /// For content that sets its own margins, such as [DetailCardStrip].
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final margin = fullWidth ? 0.0 : DetailLayout.margin;
    return SliverPadding(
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
  });

  final String title;
  final int? count;
  final VoidCallback? onViewAll;

  /// At the normal text size. Larger text gets the room it needs.
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;

  /// The height of the text on the tallest card.
  static const double _textHeight = 48;

  @override
  Widget build(BuildContext context) {
    final extraHeight =
        MediaQuery.textScalerOf(context).scale(_textHeight) - _textHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DetailLayout.margin),
          child: SectionHeader(
            title: title,
            count: count,
            onViewAll: onViewAll,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height + math.max(0, extraHeight),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: DetailLayout.margin,
            ),
            itemCount: itemCount,
            separatorBuilder: (_, _) => SizedBox(width: spacing),
            itemBuilder: itemBuilder,
          ),
        ),
      ],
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

  @override
  Widget build(BuildContext context) {
    return DetailCardStrip(
      title: title,
      height: 172,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final name = item.name.trim();
        return EntityCard(
          entityType: entityType,
          entityId: item.id,
          name: name.isEmpty ? "Unknown" : name,
          width: 95,
          imageWidth: 84,
          imageHeight: 126,
          fit: BoxFit.cover,
          onTap: () => onOpen(item.id),
        );
      },
    );
  }
}
