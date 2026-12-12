import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/notifications/weekly_pull_reminders.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";

export "package:takion/src/core/notifications/weekly_pull_reminders.dart"
    show NotificationDay;

final notificationsEnabledProvider =
    AsyncNotifierProvider<NotificationsEnabledNotifier, bool>(
      NotificationsEnabledNotifier.new,
    );

class NotificationsEnabledNotifier extends AsyncNotifier<bool> {
  static const _key = SettingsKeys.weeklyPullNotificationsEnabled;

  @override
  Future<bool> build() async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    return await dao.getBool(_key);
  }

  Future<void> setEnabled(bool enabled) async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    await dao.setBool(_key, enabled);
    state = AsyncValue.data(enabled);
  }
}

final notificationDayProvider =
    AsyncNotifierProvider<NotificationDayNotifier, NotificationDay>(
      NotificationDayNotifier.new,
    );

class NotificationDayNotifier extends AsyncNotifier<NotificationDay> {
  static const _key = SettingsKeys.weeklyPullNotificationDay;

  @override
  Future<NotificationDay> build() async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    return NotificationDay.fromName(await dao.getString(_key));
  }

  Future<void> setDay(NotificationDay day) async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    await dao.setString(_key, day.name);
    state = AsyncValue.data(day);
  }
}

Future<void> scheduleWeeklyPullNotification(dynamic ref) =>
    scheduleWeeklyPullReminders(ref.read(driftDatabaseProvider) as AppDatabase);
