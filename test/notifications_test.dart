import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/pull_list_command_service.dart";
import "package:takion/src/core/notifications/weekly_pull_reminders.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:timezone/data/latest_all.dart" as tz;
import "package:timezone/timezone.dart" as tz;

void main() {
  setUpAll(tz.initializeTimeZones);

  group("NotificationDay", () {
    test("NotificationDay weekday values are correct", () {
      expect(NotificationDay.tuesday.dartWeekday, DateTime.tuesday);
      expect(NotificationDay.wednesday.dartWeekday, DateTime.wednesday);
      expect(NotificationDay.thursday.dartWeekday, DateTime.thursday);
    });

    test("NotificationDay labels are accurate", () {
      expect(NotificationDay.tuesday.label, "Before Release Day");
      expect(NotificationDay.wednesday.label, "Release Day");
      expect(NotificationDay.thursday.label, "After Release Day");
    });
  });

  group("nextReminderTimes", () {
    tz.TZDateTime at(String zone, int month, int day, int hour) =>
        tz.TZDateTime(tz.getLocation(zone), 2026, month, day, hour, 30);

    test("is today when 8 PM has not passed", () {
      final times = nextReminderTimes(
        NotificationDay.wednesday,
        now: at("America/New_York", 7, 29, 10),
      );
      expect(times.single.toString(), startsWith("2026-07-29 20:00"));
    });

    test("is next week when 8 PM has passed", () {
      final times = nextReminderTimes(
        NotificationDay.wednesday,
        now: at("America/New_York", 7, 29, 20),
      );
      expect(times.single.toString(), startsWith("2026-08-05 20:00"));
    });

    test("stays at 8 PM when the clocks change", () {
      final times = nextReminderTimes(
        NotificationDay.thursday,
        now: at("Europe/London", 10, 20, 12),
        count: 3,
      );
      expect(times.map((t) => "${t.day} ${t.hour}"), [
        "22 20",
        "29 20",
        "5 20",
      ]);
    });
  });

  test(
    "counts the week's pulls without skipped or unfollowed comics",
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      Future<void> entry(
        int issue,
        DateTime date, {
        String status = "upcoming",
      }) => db.pullListDao.upsert(
        PullListEntriesCompanion.insert(
          id: "pull-$issue",
          userId: "local-user",
          metronIssueId: issue,
          metronSeriesId: 5,
          entryStatus: status,
          releaseDate: Value(date),
          source: "subscription",
          generatedAt: "2026-01-01",
          createdAt: "2026-01-01",
          updatedAt: "2026-01-01",
        ),
      );
      Future<void> issue(int id, int series, String storeDate) => db
          .into(db.metronIssues)
          .insert(
            MetronIssuesCompanion.insert(
              id: Value(id),
              number: "$id",
              seriesId: Value(series),
              storeDate: Value(storeDate),
            ),
          );

      await PullListCommandService(db).subscribe(seriesId: 5);
      await entry(1, DateTime(2026, 9, 9));
      await entry(2, DateTime(2026, 9, 9), status: "skipped");
      await entry(3, DateTime(2026, 9, 16));
      await issue(1, 5, "2026-09-09"); // Already on the list.
      await issue(2, 5, "2026-09-09"); // Skipped.
      await issue(4, 5, "2026-09-06"); // Sunday, the first day of the week.
      await issue(6, 5, "2026-09-13"); // The Sunday after.
      await issue(7, 9, "2026-09-09"); // Not followed.

      expect(await db.pullListDao.countPullsInWeekOf(DateTime(2026, 9, 9)), 2);
      expect(await db.pullListDao.countPullsInWeekOf(DateTime(2026, 9, 16)), 2);
      expect(await db.pullListDao.countPullsInWeekOf(DateTime(2026, 9, 23)), 0);
    },
  );
}
