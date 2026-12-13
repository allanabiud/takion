import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

Future<void> showSortBottomSheet(
  BuildContext context,
  WidgetRef ref,
  SortPreferenceContext sortContext,
  String Function(ContentSortOption) labelBuilder,
) async {
  final currentOption = ref.watch(
    sortPreferenceForContextProvider(sortContext),
  );

  await TakionBottomSheet.show(
    context: context,
    title: "Sort options",
    child: SingleChildScrollView(
      child: ChoiceRows<ContentSortOption>(
        choices: [
          for (final option in ContentSortOption.values)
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
    ),
  );
}
