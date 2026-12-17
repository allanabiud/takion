import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_motion.dart";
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
    this.footer,
    this.selected = false,
  });

  final double width;

  /// Use [corners] for it.
  final Widget cover;

  /// A [CoverCaption], or [CoverCaption.skeleton] while it loads.
  final Widget caption;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// A line under the caption, such as how much of a series is read. Give
  /// [heightFor] its height.
  final Widget? footer;

  /// Picked while choosing several, which turns it the accent color.
  final bool selected;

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

  /// The space above [footer].
  static const double footerGap = 6;

  /// How tall a card this wide is under the longest of these names.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> names,
    required double width,
    bool compact = false,
    double footerHeight = 0,
  }) {
    final padding = AppSpacing.of(context).insets(_padding);
    return width * 1.5 +
        padding.vertical +
        (footerHeight > 0 ? footerHeight + footerGap : 0) +
        CoverCaption.heightFor(
          context,
          names: names,
          width: width - padding.horizontal,
          compact: compact,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final footer = this.footer;
    final text = footer == null
        ? caption
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: footerGap,
            children: [caption, footer],
          );
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? colors.primaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.coverCard),
        clipBehavior: Clip.antiAlias,
        animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              cover,
              SpacedPadding(
                padding: _padding,
                child: selected
                    ? DefaultTextStyle.merge(
                        style: TextStyle(color: colors.onPrimaryContainer),
                        child: text,
                      )
                    : text,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
