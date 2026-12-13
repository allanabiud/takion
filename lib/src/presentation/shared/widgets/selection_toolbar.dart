import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/connected_button_group.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

typedef SelectionAction = ({IconData icon, String label, VoidCallback onTap});

/// What can be done with the rows that are selected.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    super.key,
    required this.actions,
    required this.isEnabled,
    this.isBusy = false,
  });

  final List<SelectionAction> actions;
  final bool isEnabled;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Material(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: isBusy
                ? const SizedBox(
                    height: 52,
                    child: Center(child: StarLoader.small(size: 28)),
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 3,
                      children: [
                        for (final (i, action) in actions.indexed)
                          Expanded(
                            child: ConnectedToggle(
                              label: action.label,
                              icon: action.icon,
                              isOn: false,
                              isButton: true,
                              isFirst: i == 0,
                              isLast: i == actions.length - 1,
                              offColor: isEnabled
                                  ? colors.primary
                                  : colors.surfaceContainerHighest,
                              offForeground: colors.onPrimary,
                              onTap: isEnabled ? action.onTap : null,
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Shows whether a row is selected.
class SelectionMark extends StatelessWidget {
  const SelectionMark({super.key, required this.isSelected});

  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Icon(
        isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 28,
        color: isSelected ? colors.onPrimaryContainer : colors.outline,
      ),
    );
  }
}
