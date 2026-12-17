import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// How many days in a row, up to today or yesterday, have something read.
int currentStreak(Map<DateTime, int> readsPerDay, DateTime now) {
  bool hasRead(int daysAgo) =>
      (readsPerDay[DateTime(now.year, now.month, now.day - daysAgo)] ?? 0) > 0;
  var day = hasRead(0) ? 0 : 1;
  var streak = 0;
  while (hasRead(day)) {
    day++;
    streak++;
  }
  return streak;
}

/// The streak, and the last seven days with how many comics were read on each.
class ReadingWeek extends ConsumerWidget {
  const ReadingWeek({super.key, this.onTap, this.corners, this.title});

  final VoidCallback? onTap;
  final BorderRadius? corners;

  /// Shown when the whole block opens a page.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final perDay = ref.watch(dailyReadActivityProvider).value ?? const {};
    final now = DateTime.now();
    final streak = currentStreak(perDay, now);
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];

    return Material(
      color: colors.surfaceContainer,
      borderRadius: corners ?? BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SpacedPadding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Row(
                spacing: 8,
                children: [
                  if (title case final title?) ...[
                    Icon(
                      Icons.bar_chart_rounded,
                      size: 22,
                      color: colors.primary,
                    ),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  _flexibleUnlessTitled(
                    hasTitle: title != null,
                    child: Semantics(
                      label: "Streak of $streak days",
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Icon(
                            Icons.local_fire_department,
                            size: title == null ? 32 : 24,
                            color: streak == 0
                                ? colors.onSurfaceVariant
                                : colors.tertiary,
                          ),
                          Text(
                            "$streak",
                            style:
                                (title == null
                                        ? theme.textTheme.headlineMedium
                                        : theme.textTheme.titleLarge)
                                    ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (title == null) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                streak == 1 ? "day streak" : "days in a row",
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 6,
                children: [
                  for (final day in days)
                    Expanded(
                      child: _Day(
                        date: day,
                        reads: perDay[day] ?? 0,
                        isToday: day == days.last,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.date, required this.reads, required this.isToday});

  final DateTime date;
  final int reads;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    return Semantics(
      label: "${DateFormat.EEEE(locale).format(date)}, $reads read",
      excludeSemantics: true,
      child: Column(
        spacing: 6,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: reads > 0
                    ? colors.primary
                    : colors.surfaceContainerHighest,
                shape: reads > 0
                    ? StatusIndicatorIcons.seal
                    : CircleBorder(
                        side: isToday
                            ? BorderSide(color: colors.primary, width: 2)
                            : BorderSide.none,
                      ),
              ),
              child: reads == 0
                  ? null
                  : SpacedPadding(
                      padding: const EdgeInsets.all(8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          "$reads",
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              DateFormat.E(locale).format(date),
              style: theme.textTheme.labelMedium?.copyWith(
                color: isToday ? colors.primary : colors.onSurfaceVariant,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Beside a title the streak keeps its size and sits at the end. On its own
/// it may wrap, which large text needs.
Widget _flexibleUnlessTitled({required bool hasTitle, required Widget child}) =>
    hasTitle ? child : Flexible(child: child);
