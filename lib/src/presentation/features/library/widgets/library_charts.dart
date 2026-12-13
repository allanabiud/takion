import "dart:math" as math;

import "package:fl_chart/fl_chart.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/library/providers/stats_trends.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";

/// Counts over time, one bar for each day, month or year.
class TrendBarChart extends StatelessWidget {
  const TrendBarChart({super.key, required this.data, required this.unit});

  final List<TrendPoint> data;

  /// What is counted, after a number: "read" or "added".
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final highest = data.reduce((a, b) => b.count > a.count ? b : a);
    final interval = _interval(highest.count);
    final top = highest.count == 0
        ? interval
        : (highest.count / interval).ceil() * interval;

    return Semantics(
      label: highest.count == 0
          ? "Bar chart, nothing $unit"
          : "Bar chart, most on ${highest.description}: "
                "${highest.count} $unit",
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot = (constraints.maxWidth - _axisWidth) / data.length;
            final barWidth = (slot * 0.6).clamp(3.0, 22.0);
            return BarChart(
              duration: AppMotion.of(context, AppMotion.standardDuration),
              curve: AppMotion.standard,
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: top.toDouble(),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: interval.toDouble(),
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: interval.toDouble(),
                      reservedSize: _axisWidth,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text("${value.toInt()}", style: labelStyle),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= data.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            data[index].label,
                            style: labelStyle?.copyWith(fontSize: 12),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchExtraThreshold: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 200,
                  ),
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => colorScheme.surfaceContainerHigh,
                    getTooltipItem: (group, _, rod, _) {
                      if (group.x >= data.length) return null;
                      final point = data[group.x];
                      return BarTooltipItem(
                        "${point.count} $unit\n${point.description}",
                        TextStyle(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (final (index, point) in data.indexed)
                    BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: point.count.toDouble(),
                          width: barWidth,
                          color: colorScheme.primary,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadius.inner),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static const _axisWidth = 36.0;

  /// A round step that gives at most five grid lines.
  static int _interval(int highest) {
    for (var scale = 1; ; scale *= 10) {
      for (final step in const [1, 2, 5]) {
        if (highest <= step * scale * 5) return step * scale;
      }
    }
  }
}

class StatBarTable extends StatelessWidget {
  const StatBarTable({
    super.key,
    required this.items,
    this.color,
    this.labelWidth = 120,
  });

  final List<MapEntry<String, int>> items;
  final Color? color;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barColor = color ?? theme.colorScheme.primary;

    if (items.isEmpty) return const SizedBox.shrink();

    final maxCount = items.map((e) => e.value).reduce((a, b) => a > b ? a : b);

    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: items.map((item) {
          final fraction = maxCount > 0 ? item.value / maxCount : 0.0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: math.min(
                    labelWidth * scale,
                    constraints.maxWidth * 0.45,
                  ),
                  child: Text(
                    item.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.inner),
                    child: SizedBox(
                      height: 18,
                      child: Stack(
                        children: [
                          Container(color: barColor.withValues(alpha: 0.12)),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.0, end: fraction),
                            duration: AppMotion.of(
                              context,
                              AppMotion.standardDuration,
                            ),
                            curve: AppMotion.standard,
                            builder: (context, animFraction, _) {
                              return FractionallySizedBox(
                                widthFactor: animFraction.clamp(0.0, 1.0),
                                child: Container(
                                  color: barColor.withValues(alpha: 0.7),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 32 * scale,
                  child: AnimatedCounterText(
                    value: item.value,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
