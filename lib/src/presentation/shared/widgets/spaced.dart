import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";

/// An empty space in a column that follows the chosen spacing.
class VGap extends StatelessWidget {
  const VGap(this.height, {super.key});

  final double height;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: AppSpacing.of(context).size(height));
}

/// An empty space in a row that follows the chosen spacing.
class HGap extends StatelessWidget {
  const HGap(this.width, {super.key});

  final double width;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: AppSpacing.of(context).size(width));
}

/// A [Padding] that follows the chosen spacing.
class SpacedPadding extends StatelessWidget {
  const SpacedPadding({super.key, required this.padding, this.child});

  /// The padding when the spacing is comfortable.
  final EdgeInsets padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: AppSpacing.of(context).insets(padding), child: child);
}

/// A [SliverPadding] that follows the chosen spacing.
class SliverSpacedPadding extends StatelessWidget {
  const SliverSpacedPadding({super.key, required this.padding, this.sliver});

  /// The padding when the spacing is comfortable.
  final EdgeInsets padding;
  final Widget? sliver;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: AppSpacing.of(context).insets(padding),
    sliver: sliver,
  );
}
