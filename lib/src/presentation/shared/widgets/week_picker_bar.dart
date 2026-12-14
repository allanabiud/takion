import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";

/// Moves between weeks. The middle button opens a calendar.
class WeekPickerBar extends ConsumerWidget {
  const WeekPickerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selected = ref.watch(selectedWeekProvider);
    final notifier = ref.read(selectedWeekProvider.notifier);

    Future<void> pickDate() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: selected,
        firstDate: DateTime(1900),
        lastDate: DateTime(2100),
      );
      if (picked != null) notifier.setDate(picked);
    }

    return SpacedPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            _Segment(
              tooltip: "Previous week",
              isFirst: true,
              onTap: notifier.previousWeek,
              child: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: _Segment(
                tooltip: "Choose a date",
                onTap: pickDate,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          DateFormatter.dayRange(
                            weekStart(selected),
                            weekEnd(selected),
                          ),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _Segment(
              tooltip: "Next week",
              isLast: true,
              onTap: notifier.nextWeek,
              child: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.isFirst = false,
    this.isLast = false,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.horizontal(
          left: isFirst ? outer : inner,
          right: isLast ? outer : inner,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: child,
          ),
        ),
      ),
    );
  }
}
