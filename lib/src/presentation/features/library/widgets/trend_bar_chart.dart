import "dart:math" as math;

import "package:flutter/services.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";

/// Counts over time, one bar for each day, month or year.
///
/// The numbers are written on the bars where they fit, so the bars get the
/// whole width. Tap or slide over the chart to read any of them in full.
class TrendBarChart extends StatefulWidget {
  const TrendBarChart({super.key, required this.data, required this.unit});

  final List<TrendPoint> data;

  /// What is counted, after a number: "read" or "added".
  final String unit;

  @override
  State<TrendBarChart> createState() => _TrendBarChartState();
}

class _TrendBarChartState extends State<TrendBarChart> {
  static const double _barsHeight = 150;

  int? _selected;

  @override
  void didUpdateWidget(TrendBarChart old) {
    super.didUpdateWidget(old);
    if (old.data.length != widget.data.length ||
        old.data.first.description != widget.data.first.description) {
      _selected = null;
    }
  }

  void _select(int? index) {
    if (index == _selected) return;
    if (index != null) HapticFeedback.selectionClick();
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final highest = data.reduce((a, b) => b.count > a.count ? b : a);
    final selected = _selected;
    final shown = selected == null ? highest : data[selected];
    final hasYears = data.any((point) => point.year.isNotEmpty);
    final labelStyle = theme.textTheme.labelSmall!.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.2,
    );

    return Semantics(
      label: highest.count == 0
          ? "Bar chart, nothing ${widget.unit}"
          : "Bar chart, most: ${highest.description}: "
                "${highest.count} ${widget.unit}",
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              highest.count == 0
                  ? "Nothing ${widget.unit} yet"
                  : selected == null
                  ? "Most: ${shown.description}, ${shown.count} ${widget.unit}"
                  : "${shown.description}: ${shown.count} ${widget.unit}",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: selected == null
                    ? colors.onSurfaceVariant
                    : colors.primary,
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
                final slot = constraints.maxWidth / data.length;
                int at(Offset position) =>
                    (position.dx / slot).floor().clamp(0, data.length - 1);

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final index = at(details.localPosition);
                    _select(index == _selected ? null : index);
                  },
                  onHorizontalDragUpdate: (details) =>
                      _select(at(details.localPosition)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (index, point) in data.indexed)
                        Expanded(
                          child: _Bar(
                            point: point,
                            fraction: highest.count == 0
                                ? 0
                                : point.count / highest.count,
                            height: _barsHeight * scale,
                            width: (slot * 0.68).clamp(3, 34),
                            isFaded: selected != null && selected != index,
                            showsCount:
                                slot >= 20 * scale ||
                                index == selected ||
                                (selected == null && identical(point, highest)),
                            label: slot >= 34 * scale
                                ? point.label
                                : point.shortLabel,
                            hasYears: hasYears,
                            labelStyle: labelStyle,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.point,
    required this.fraction,
    required this.height,
    required this.width,
    required this.isFaded,
    required this.showsCount,
    required this.label,
    required this.hasYears,
    required this.labelStyle,
  });

  final TrendPoint point;
  final double fraction;
  final double height;
  final double width;
  final bool isFaded;
  final bool showsCount;
  final String label;
  final bool hasYears;
  final TextStyle labelStyle;

  /// Text that may be wider than its bar, over the empty space beside it.
  Widget _free(String text, TextStyle style) => SizedBox(
    height: 18,
    child: OverflowBox(
      maxWidth: 56,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isEmpty = point.count == 0;
    final radius = math.min<double>(AppRadius.inner, width / 2);
    final barSpace = height - 20;
    final color = isEmpty ? colors.surfaceContainerHighest : colors.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (showsCount && !isEmpty)
                _free(
                  NumberFormat.compact().format(point.count),
                  labelStyle.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fraction),
                duration: AppMotion.of(context, AppMotion.expressiveDuration),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.fadeDuration),
                  width: width,
                  // An empty day is still a place on the line.
                  height: math.max(isEmpty ? 4 : 6, barSpace * value),
                  decoration: BoxDecoration(
                    color: isFaded ? color.withValues(alpha: 0.35) : color,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(radius),
                      bottom: Radius.circular(math.min(2, radius)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        _free(label, labelStyle),
        if (hasYears)
          _free(
            point.year,
            labelStyle.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}
