import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/section_header.dart";

/// A heading and what it is about. Every heading takes the same height, with
/// or without a count and an arrow, so all sections are spaced alike.
class TitledSection extends StatelessWidget {
  const TitledSection({
    super.key,
    required this.title,
    required this.child,
    this.count,
    this.onViewAll,
    this.headerMargin = 0,
  });

  final String title;
  final int? count;
  final VoidCallback? onViewAll;

  /// For content that sets its own side margins.
  final double headerMargin;
  final Widget child;

  static const double headerHeight = 40;
  static const double gap = 4;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      SpacedPadding(
        padding: EdgeInsets.symmetric(horizontal: headerMargin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: headerHeight),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: SectionHeader(
              title: title,
              count: count,
              onViewAll: onViewAll,
            ),
          ),
        ),
      ),
      const SizedBox(height: gap),
      child,
    ],
  );
}
