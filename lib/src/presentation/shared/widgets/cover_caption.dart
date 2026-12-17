import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";
import "package:takion/src/presentation/shared/widgets/text_block.dart";

/// The text under a cover: a short label with the status icons at the other
/// end of its line, then the name. The icons come first so that they line up
/// with the cards beside it however long the names are.
/// The gaps of a [CoverCaption] while it loads, at its height.
class _CaptionSkeleton extends StatelessWidget {
  const _CaptionSkeleton({required this.hasName, required this.compact});

  final bool hasName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = CoverCaption._style(context, compact: compact);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: CoverCaption._labelHeight(context, compact: compact),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SkeletonLine(
              width: 36,
              style: style.copyWith(
                fontSize: CoverCaption._labelSize(compact: compact),
              ),
            ),
          ),
        ),
        if (hasName) ...[
          const SizedBox(height: CoverCaption._gap),
          SkeletonLine(width: 80, style: style),
        ],
      ],
    );
  }
}

class CoverCaption extends StatelessWidget {
  const CoverCaption({
    super.key,
    required this.label,
    required this.name,
    this.status,
    this.compact = false,
  });

  /// Its gaps while it loads: the number, and a line of the name when
  /// [hasName].
  static Widget skeleton({bool hasName = true, bool compact = false}) =>
      _CaptionSkeleton(hasName: hasName, compact: compact);

  /// Such as the issue number or the year.
  final String? label;
  final String? name;
  final Widget? status;
  final bool compact;

  static const double _gap = 2;

  /// The height of the status icons.
  static double statusSize({bool compact = false}) => compact ? 22 : 24;

  static TextStyle _style(BuildContext context, {required bool compact}) =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: compact ? 12 : 13,
        height: 1.25,
        fontWeight: FontWeight.w500,
      );

  static double _labelSize({required bool compact}) => compact ? 15 : 17;

  static double _labelHeight(BuildContext context, {required bool compact}) =>
      math.max(
        statusSize(compact: compact),
        MediaQuery.textScalerOf(context).scale(_labelSize(compact: compact)) *
            1.25,
      );

  /// How tall the caption of the longest of these names is.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> names,
    required double width,
    bool compact = false,
  }) {
    final name = textBlockHeight(
      context,
      names,
      style: _style(context, compact: compact),
      width: width,
      maxLines: 2,
    );
    return _labelHeight(context, compact: compact) +
        (name == 0 ? 0 : name + _gap);
  }

  @override
  Widget build(BuildContext context) {
    final style = _style(context, compact: compact);
    final label = this.label?.trim() ?? "";
    final name = this.name?.trim() ?? "";
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty || status != null)
          SizedBox(
            height: _labelHeight(context, compact: compact),
            child: LayoutBuilder(
              builder: (context, constraints) => _buildLabelLine(
                context,
                label,
                style.copyWith(
                  fontSize: _labelSize(compact: compact),
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
                constraints.maxWidth,
              ),
            ),
          ),
        if (name.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: _gap),
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
      ],
    );
  }

  /// The label gets all the width it needs, and the status icons the rest.
  Widget _buildLabelLine(
    BuildContext context,
    String label,
    TextStyle style,
    double width,
  ) {
    final status = this.status;
    final text = Text(label, maxLines: 1, softWrap: false, style: style);
    final fitted = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: text,
    );
    if (status == null) return Row(children: [Expanded(child: fitted)]);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // Large text leaves at least a third for the icons.
    final labelWidth = math.min(painter.width.ceilToDouble(), width * 2 / 3);
    painter.dispose();
    return Row(
      children: [
        SizedBox(width: labelWidth, child: fitted),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: 1,
            child: status,
          ),
        ),
      ],
    );
  }
}
