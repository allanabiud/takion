import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/appearance_options.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void showAppearanceSettings(BuildContext context) {
  TakionBottomSheet.show(
    context: context,
    title: "Appearance",
    child: const SingleChildScrollView(child: AppearanceOptions()),
  );
}
