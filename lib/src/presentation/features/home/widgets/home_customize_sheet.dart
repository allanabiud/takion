import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/home/providers/home_sections_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void showHomeCustomizeSheet(BuildContext context) {
  TakionBottomSheet.show<void>(
    context: context,
    title: "Customize home",
    actions: const [_ResetButton()],
    child: const _HomeSectionRows(),
  );
}

class _ResetButton extends ConsumerWidget {
  const _ResetButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () => ref.read(homeSectionsProvider.notifier).reset(),
    child: const Text("Reset"),
  );
}

/// The sections of the home page, to drag into another order or turn off.
class _HomeSectionRows extends ConsumerWidget {
  const _HomeSectionRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final notifier = ref.read(homeSectionsProvider.notifier);
    final settings =
        ref.watch(homeSectionsProvider).value ?? HomeSectionsNotifier.initial;

    return ReorderableListView.builder(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      itemCount: settings.length,
      onReorderItem: notifier.move,
      proxyDecorator: (child, _, _) => Material(
        elevation: 6,
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.group),
        child: child,
      ),
      itemBuilder: (context, index) {
        final (:section, :isShown) = settings[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(section),
          index: index,
          child: GroupedSurface(
            isFirst: index == 0,
            isLast: index == settings.length - 1,
            horizontalMargin: 0,
            color: SheetRows.color(context),
            child: SettingsSwitchRow(
              leading: ReorderableDragStartListener(
                index: index,
                child: Semantics(
                  label: "Move ${section.title}",
                  child: SizedBox.square(
                    dimension: 24,
                    child: Icon(
                      Icons.drag_handle_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              icon: section.icon,
              title: section.title,
              value: isShown,
              onChanged: (isShown) =>
                  notifier.setShown(section, isShown: isShown),
            ),
          ),
        );
      },
    );
  }
}
