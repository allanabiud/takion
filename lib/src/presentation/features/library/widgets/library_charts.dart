import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";

/// Amounts compared with each other, one bar to a line.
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
          return SpacedPadding(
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
                const HGap(12),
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
                const HGap(8),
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
