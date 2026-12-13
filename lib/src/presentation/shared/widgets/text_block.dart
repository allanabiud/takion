import "dart:math" as math;

import "package:material_ui/material_ui.dart";

/// How tall the longest of [texts] is. Sideways lists need a height up front,
/// and a fixed one leaves a gap below short names or cuts off large text.
double textBlockHeight(
  BuildContext context,
  Iterable<String> texts, {
  required TextStyle? style,
  required double width,
  required int maxLines,
}) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
    ellipsis: "…",
  );
  final effective = MediaQuery.boldTextOf(context)
      ? style?.copyWith(fontWeight: FontWeight.bold)
      : style;
  var height = 0.0;
  for (final text in texts.toSet()) {
    if (text.trim().isEmpty) continue;
    painter
      ..text = TextSpan(text: text.trim(), style: effective)
      ..layout(maxWidth: width);
    height = math.max(height, painter.height);
  }
  painter.dispose();
  return height.ceilToDouble();
}
