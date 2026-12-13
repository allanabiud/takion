import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/notifications/notification_service.dart";
import "package:takion/src/core/notifications/notification_settings_provider.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_helpers.dart";
import "package:takion/src/presentation/features/settings/widgets/settings_row.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void showNotificationSettings(BuildContext context, WidgetRef ref) {
  TakionBottomSheet.show(
    context: context,
    title: "Notifications",
    child: Consumer(
      builder: (context, ref, _) {
        final enabledAsync = ref.watch(notificationsEnabledProvider);
        final dayAsync = ref.watch(notificationDayProvider);
        final enabled = enabledAsync.value ?? false;
        final selectedDay = dayAsync.value ?? NotificationDay.wednesday;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildSettingsGroup(context, "Pull notifications", [
                SettingsSwitchRow(
                  icon: Icons.notifications_outlined,
                  title: "Weekly reminder",
                  subtitle: "Tells you what is on your pull list",
                  value: enabled,
                  onChanged: enabledAsync.isLoading
                      ? null
                      : (v) async {
                          if (v) {
                            final granted = await NotificationService.instance
                                .requestPermissions();
                            if (!granted) {
                              if (context.mounted) {
                                TakionAlerts.info(
                                  context,
                                  "Allow notifications for Takion in your "
                                  "phone's settings first",
                                );
                              }
                              return;
                            }
                            await NotificationService.instance
                                .requestExactAlarmPermission();
                          }
                          await ref
                              .read(notificationsEnabledProvider.notifier)
                              .setEnabled(v);
                          await scheduleWeeklyPullNotification(ref);
                        },
                ),
                SettingsRow(
                  icon: Icons.calendar_today_outlined,
                  title: "Remind me on",
                  subtitle: switch (selectedDay) {
                    NotificationDay.tuesday =>
                      "The day before release day, at 8:00 PM",
                    NotificationDay.wednesday => "Release day, at 8:00 PM",
                    NotificationDay.thursday =>
                      "The day after release day, at 8:00 PM",
                  },
                  below: ConnectedButtonGroup<NotificationDay>(
                    offColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    buttons: const [
                      ConnectedButton(
                        value: NotificationDay.tuesday,
                        label: "Tuesday",
                      ),
                      ConnectedButton(
                        value: NotificationDay.wednesday,
                        label: "Wednesday",
                      ),
                      ConnectedButton(
                        value: NotificationDay.thursday,
                        label: "Thursday",
                      ),
                    ],
                    selected: selectedDay,
                    onSelected: !enabled || dayAsync.isLoading
                        ? null
                        : (day) async {
                            await ref
                                .read(notificationDayProvider.notifier)
                                .setDay(day);
                            await scheduleWeeklyPullNotification(ref);
                          },
                  ),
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
