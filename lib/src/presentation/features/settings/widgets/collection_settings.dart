import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/settings/providers/settings_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_helpers.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_row.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void showCollectionSettings(BuildContext context, WidgetRef ref) {
  TakionBottomSheet.show(
    context: context,
    title: "Library",
    child: Consumer(
      builder: (context, ref, _) {
        final formatAsync = ref.watch(collectionDefaultFormatProvider);
        final selected = formatAsync.maybeWhen(
          data: (value) => value,
          orElse: () => CollectionDefaultFormat.print,
        );

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildSettingsGroup(context, "New comics", [
                SettingsRow(
                  icon: Icons.menu_book_outlined,
                  title: "Default format",
                  subtitle: "For comics you add to your collection",
                  below: ConnectedButtonGroup(
                    offColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    buttons: const [
                      ConnectedButton(
                        value: CollectionDefaultFormat.print,
                        label: "Print",
                      ),
                      ConnectedButton(
                        value: CollectionDefaultFormat.digital,
                        label: "Digital",
                      ),
                      ConnectedButton(
                        value: CollectionDefaultFormat.both,
                        label: "Both",
                      ),
                    ],
                    selected: selected,
                    onSelected: formatAsync.isLoading
                        ? null
                        : ref
                              .read(collectionDefaultFormatProvider.notifier)
                              .setDefaultFormat,
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              buildSettingsGroup(context, "Automatic", [
                SettingsSwitchRow(
                  icon: Icons.bookmark_added_outlined,
                  title: "Collect when read",
                  subtitle: "Comics you mark as read join your collection",
                  value: ref.watch(autoCollectOnReadProvider).value ?? false,
                  onChanged: ref
                      .read(autoCollectOnReadProvider.notifier)
                      .setEnabled,
                ),
                SettingsSwitchRow(
                  icon: Icons.shopping_bag_outlined,
                  title: "Collect pulls",
                  subtitle: "Pulls join your collection once they are out",
                  value: ref.watch(autoPullToCollectionProvider).value ?? false,
                  onChanged: ref
                      .read(autoPullToCollectionProvider.notifier)
                      .setEnabled,
                ),
              ]),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    ),
  );
}
