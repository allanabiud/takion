import "package:flutter_timezone/flutter_timezone.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/notifications/notification_service.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:timezone/data/latest_all.dart" as tz;
import "package:timezone/timezone.dart" as tz;

enum NotificationDay {
  tuesday("Before Release Day", DateTime.tuesday),
  wednesday("Release Day", DateTime.wednesday),
  thursday("After Release Day", DateTime.thursday);

  const NotificationDay(this.label, this.dartWeekday);
  final String label;
  final int dartWeekday;

  static NotificationDay fromName(String? name) =>
      values.asNameMap()[name] ?? wednesday;
}

/// Sets the time zone reminders are scheduled in. Each isolate needs this.
Future<void> initLocalTimeZone() async {
  tz.initializeTimeZones();
  try {
    final timeZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZone.identifier));
  } catch (e) {
    AppLogger.warning(
      "Failed to initialize local timezone, falling back to UTC",
      error: e,
    );
    tz.setLocalLocation(tz.getLocation("UTC"));
  }
}

/// The next [count] times it is 8 PM on [day], from [now] on.
List<tz.TZDateTime> nextReminderTimes(
  NotificationDay day, {
  required tz.TZDateTime now,
  int count = 1,
}) {
  var daysUntil = (day.dartWeekday - now.weekday) % DateTime.daysPerWeek;
  if (daysUntil == 0 && now.hour >= 20) daysUntil = DateTime.daysPerWeek;
  return [
    for (var week = 0; week < count; week++)
      // Counting days, not hours, stays right when the clocks change.
      tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + daysUntil + week * DateTime.daysPerWeek,
        20,
      ),
  ];
}

/// Schedules a reminder for each of the coming weeks that has pulls.
///
/// One repeating reminder would keep announcing the number it was made with.
/// This runs after background syncs too, which keeps the numbers current
/// when the app is not opened.
Future<void> scheduleWeeklyPullReminders(AppDatabase db) async {
  final enabled = await db.settingsDao.getBool(
    SettingsKeys.weeklyPullNotificationsEnabled,
  );
  if (!enabled) {
    await NotificationService.instance.scheduleWeeklyPulls(const {});
    return;
  }

  final day = NotificationDay.fromName(
    await db.settingsDao.getString(SettingsKeys.weeklyPullNotificationDay),
  );
  final times = nextReminderTimes(
    day,
    now: tz.TZDateTime.now(tz.local),
    count: NotificationService.reminderWeeks,
  );
  await NotificationService.instance.scheduleWeeklyPulls({
    for (final time in times)
      time: await db.pullListDao.countPullsInWeekOf(time),
  });
}
