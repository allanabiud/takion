import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

Future<void> showSortBottomSheet(
  BuildContext context,
  WidgetRef ref,
  SortPreferenceContext sortContext,
  String Function(ContentSortOption) labelBuilder, {
  String title = "Sort options",

  /// Below the choices, such as a way to group the list.
  Widget? extra,
}) async {
  final currentOption = ref.watch(
    sortPreferenceForContextProvider(sortContext),
  );

  await TakionBottomSheet.show(
    context: context,
    title: title,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChoiceRows<ContentSortOption>(
            choices: [
              for (final option in sortContext.options)
                (value: option, label: labelBuilder(option), icon: null),
            ],
            selected: {currentOption},
            onSelected: (option) {
              ref
                  .read(sortPreferencesProvider.notifier)
                  .setPreference(sortContext, option);
              Navigator.pop(context);
            },
          ),
          if (extra != null) ...[const VGap(12), extra],
        ],
      ),
    ),
  );
}
