import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/presentation/features/settings/providers/reading_goal_provider.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class ReadingGoalCard extends ConsumerStatefulWidget {
  const ReadingGoalCard({super.key});

  @override
  ConsumerState<ReadingGoalCard> createState() => _ReadingGoalCardState();
}

class _ReadingGoalCardState extends ConsumerState<ReadingGoalCard> {
  ReadingGoalProgress? _lastKnownProgress;

  @override
  Widget build(BuildContext context) {
    final goalAsync = ref.watch(readingGoalProvider);
    final progressAsync = ref.watch(readingGoalProgressProvider);

    return goalAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (goal) {
        if (goal == null) return const SizedBox.shrink();

        if (progressAsync.hasValue) {
          _lastKnownProgress = progressAsync.value;
        }

        final progressValue =
            _lastKnownProgress ??
            (progressAsync.hasValue ? progressAsync.value : null);
        final progress = progressValue?.readCount ?? 0;
        final target = goal.target;
        final percent = (progressValue?.percentComplete ?? 0.0).clamp(0.0, 1.0);

        final theme = Theme.of(context);
        final ink = theme.colorScheme.onSecondaryContainer;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          "Reading goal",
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: "Edit goal",
                        icon: const Icon(Icons.edit_outlined),
                        color: ink,
                        onPressed: () => _showEditGoalSheet(context, ref, goal),
                      ),
                      IconButton(
                        tooltip: "Remove goal",
                        icon: const Icon(Icons.delete_outline),
                        color: ink,
                        onPressed: ref
                            .read(readingGoalProvider.notifier)
                            .clearGoal,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedCounterText(
                          value: progress,
                          suffix: " of $target",
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          goal.period == "yearly"
                              ? "comics read this year"
                              : "comics read this month",
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        WavyProgress(
                          value: percent,
                          trackColor: ink.withValues(alpha: 0.2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showEditGoalSheet(
    BuildContext context,
    WidgetRef ref,
    ReadingGoal current,
  ) {
    var target = current.target;
    var period = current.period;

    TakionBottomSheet.show<void>(
      context: context,
      title: "Set reading goal",
      child: StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: "Target (issues)",
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  controller: TextEditingController(text: target.toString()),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed != null && parsed > 0) {
                      target = parsed;
                    }
                  },
                ),
                const SizedBox(height: 16),
                ConnectedButtonGroup(
                  buttons: const [
                    ConnectedButton(value: "monthly", label: "Monthly"),
                    ConnectedButton(value: "yearly", label: "Yearly"),
                  ],
                  selected: period,
                  onSelected: (v) => setModalState(() => period = v),
                ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () async {
                      await ref
                          .read(readingGoalProvider.notifier)
                          .setGoal(ReadingGoal(target: target, period: period));
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text("Save"),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
