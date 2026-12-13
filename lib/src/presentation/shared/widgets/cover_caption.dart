import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/text_block.dart";

/// The text under a cover: a short label with the status icons at the other
/// end of its line, then the name. The icons come first so that they line up
/// with the cards beside it however long the names are.
class CoverCaption extends StatelessWidget {
  const CoverCaption({
    super.key,
    required this.label,
    required this.name,
    this.status,
    this.compact = false,
  });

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
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      fontSize: _labelSize(compact: compact),
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                ?status,
              ],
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
}
