import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/cover_caption.dart";

/// A cover with its caption on one surface. Next to each other, cards are as
/// tall as the tallest, so short names leave no ragged edge.
class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.width,
    required this.cover,
    required this.caption,
    this.onTap,
    this.onLongPress,
  });

  final double width;

  /// Use [corners] for it.
  final Widget cover;
  final CoverCaption caption;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The width of a card in a sideways list.
  static double widthOf(BuildContext context) =>
      AppSpacing.of(context).cover(132);

  /// The space between two cards.
  static double gapOf(BuildContext context) => AppSpacing.of(context).size(8);
  static const BorderRadius corners = BorderRadius.vertical(
    top: Radius.circular(AppRadius.coverCard),
    bottom: Radius.circular(AppRadius.inner),
  );
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(10, 8, 10, 10);

  /// How tall a card this wide is under the longest of these names.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> names,
    required double width,
    bool compact = false,
  }) {
    final padding = AppSpacing.of(context).insets(_padding);
    return width * 1.5 +
        padding.vertical +
        CoverCaption.heightFor(
          context,
          names: names,
          width: width - padding.horizontal,
          compact: compact,
        );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppRadius.coverCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            cover,
            SpacedPadding(padding: _padding, child: caption),
          ],
        ),
      ),
    ),
  );
}
