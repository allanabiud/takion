import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/cover_card.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";

/// Cards in columns of about 130 points, for a list shown as covers. Every
/// row is as tall as [heightFor] says for the width of a column.
class SliverCoverGrid extends StatelessWidget {
  const SliverCoverGrid({
    super.key,
    required this.itemCount,
    required this.heightFor,
    required this.itemBuilder,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final int itemCount;
  final double Function(BuildContext context, double width) heightFor;
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;
  final EdgeInsets padding;

  /// The few longest of these names, which decide how tall the cards are, so
  /// that a long list is not measured name by name.
  static List<String> longestNames(Iterable<String> names, {int count = 4}) {
    final sorted = names.toList()..sort((a, b) => b.length - a.length);
    return sorted.take(count).toList();
  }

  /// How many columns fit in this width.
  static int columnsFor(double width) => (width / 130).ceil().clamp(2, 8);

  @override
  Widget build(BuildContext context) => SliverSpacedPadding(
    padding: padding,
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        final spacing = CoverCard.gapOf(context);
        final width = constraints.crossAxisExtent;
        final columns = columnsFor(width);
        final cardWidth = (width - spacing * (columns - 1)) / columns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: heightFor(context, cardWidth),
          ),
          itemCount: itemCount,
          itemBuilder: (context, index) =>
              itemBuilder(context, index, cardWidth),
        );
      },
    ),
  );
}
