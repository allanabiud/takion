import "package:flutter/foundation.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "package:timezone/timezone.dart" as tz;

import "package:takion/src/core/logging/app_logger.dart";

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _channelId = "weekly_pull_channel";
  static const _channelName = "Weekly Pull Summary";
  static const _myPullsPayload = "my_pulls";

  /// The first of [reminderWeeks] IDs in a row, one for each week ahead.
  static const _notificationId = 1001;
  static const reminderWeeks = 4;

  static const _syncChannelId = "drive_sync_channel";
  static const _syncChannelName = "Drive Sync";
  static const _syncNotificationId = 2001;

  static const _metronSyncChannelId = "metron_sync_channel";
  static const _metronSyncChannelName = "Metron Sync";
  static const _metronSyncNotificationId = 3001;

  bool Function()? onNavigateToMyPulls;

  bool _pendingNavigateToMyPulls = false;
  bool get hasPendingMyPullsNavigation => _pendingNavigateToMyPulls;

  List<({tz.TZDateTime time, int count})>? _scheduledReminders;
  Future<void> _lastSchedule = Future.value();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const androidSettings = AndroidInitializationSettings(
      "@drawable/ic_notification",
    );
    const settings = InitializationSettings(android: androidSettings);

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _onNotificationResponse,
        onDidReceiveBackgroundNotificationResponse:
            backgroundNotificationHandler,
      );

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        const channel = AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: "Weekly summary of your comic pulls",
          importance: Importance.high,
        );
        await android.createNotificationChannel(channel);

        const syncChannel = AndroidNotificationChannel(
          _syncChannelId,
          _syncChannelName,
          description: "Notifications for Google Drive sync status",
          importance: Importance.low,
        );
        await android.createNotificationChannel(syncChannel);

        const metronSyncChannel = AndroidNotificationChannel(
          _metronSyncChannelId,
          _metronSyncChannelName,
          description: "Notifications for Metron sync status",
          importance: Importance.low,
        );
        await android.createNotificationChannel(metronSyncChannel);
      }

      AppLogger.info("Notification service initialized");
    } catch (e) {
      AppLogger.warning("Notification service init failed", error: e);
    }
  }

  Future<void> showSyncNotification({
    required String title,
    required String body,
    bool isOngoing = false,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      _syncChannelId,
      _syncChannelName,
      channelDescription: "Notifications for Google Drive sync status",
      importance: Importance.low,
      priority: Priority.low,
      icon: "ic_notification",
      ongoing: isOngoing,
      autoCancel: !isOngoing,
      showProgress: isOngoing,
      indeterminate: isOngoing,
      showWhen: true,
    );
    final details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(
        id: _syncNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      AppLogger.warning("Failed to show sync notification", error: e);
    }
  }

  Future<void> cancelSyncNotification() async {
    try {
      await _plugin.cancel(id: _syncNotificationId);
    } catch (e) {
      AppLogger.warning("Failed to cancel sync notification", error: e);
    }
  }

  Future<void> showMetronSyncNotification({
    required String title,
    required String body,
    bool isOngoing = true,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      _metronSyncChannelId,
      _metronSyncChannelName,
      channelDescription: "Notifications for Metron sync status",
      importance: Importance.low,
      priority: Priority.low,
      icon: "ic_notification",
      ongoing: isOngoing,
      autoCancel: !isOngoing,
      showProgress: isOngoing,
      indeterminate: isOngoing,
      showWhen: true,
    );
    final details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(
        id: _metronSyncNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      AppLogger.warning("Failed to show Metron sync notification", error: e);
    }
  }

  Future<void> updateMetronSyncProgress({
    required int progress,
    required int maxProgress,
    required String body,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      _metronSyncChannelId,
      _metronSyncChannelName,
      channelDescription: "Notifications for Metron sync status",
      importance: Importance.low,
      priority: Priority.low,
      icon: "ic_notification",
      ongoing: true,
      autoCancel: false,
      showProgress: true,
      progress: progress,
      maxProgress: maxProgress,
      indeterminate: false,
      showWhen: true,
    );
    final details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(
        id: _metronSyncNotificationId,
        title: "Metron Syncing",
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      AppLogger.warning("Failed to update Metron sync notification", error: e);
    }
  }

  Future<void> cancelMetronSyncNotification() async {
    try {
      await _plugin.cancel(id: _metronSyncNotificationId);
    } catch (e) {
      AppLogger.warning("Failed to cancel Metron sync notification", error: e);
    }
  }

  Future<void> checkPendingNotificationLaunch() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details != null &&
          details.didNotificationLaunchApp &&
          details.notificationResponse != null) {
        _onNotificationResponse(details.notificationResponse!);
      }
    } catch (e) {
      AppLogger.debug("Pending notification launch check skipped: $e");
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    if (response.notificationResponseType !=
        NotificationResponseType.selectedNotification) {
      return;
    }
    // Sync notifications have no payload and only open the app.
    if (response.payload == _myPullsPayload) {
      _pendingNavigateToMyPulls = true;
      tryNavigateToMyPulls();
    }
  }

  bool tryNavigateToMyPulls() {
    if (!_pendingNavigateToMyPulls) return false;
    if (onNavigateToMyPulls != null) {
      final handled = onNavigateToMyPulls!();
      if (handled) {
        _pendingNavigateToMyPulls = false;
        return true;
      }
    }
    return false;
  }

  /// Replaces the weekly reminders with one for each time in [pullsByTime]
  /// that has any pulls.
  Future<void> scheduleWeeklyPulls(Map<tz.TZDateTime, int> pullsByTime) {
    // One at a time, so the latest settings are always the ones left in place.
    return _lastSchedule = _lastSchedule.then(
      (_) => _replaceWeeklyPulls(pullsByTime),
    );
  }

  Future<void> _replaceWeeklyPulls(Map<tz.TZDateTime, int> pullsByTime) async {
    final reminders = [
      for (final MapEntry(key: time, value: count) in pullsByTime.entries)
        if (count > 0) (time: time, count: count),
    ];
    if (listEquals(reminders, _scheduledReminders)) return;
    _scheduledReminders = null;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: "Weekly summary of your comic pulls",
        importance: Importance.high,
        priority: Priority.high,
        icon: "ic_notification",
      ),
    );

    try {
      for (var i = 0; i < reminderWeeks; i++) {
        await _plugin.cancel(id: _notificationId + i);
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final isExact = await android?.canScheduleExactNotifications() ?? false;

      for (final (i, (:time, :count)) in reminders.indexed) {
        await _plugin.zonedSchedule(
          id: _notificationId + i,
          title: "Weekly Pull Summary",
          body: count == 1
              ? "You have 1 pull this week"
              : "You have $count pulls this week",
          scheduledDate: time,
          notificationDetails: details,
          payload: _myPullsPayload,
          androidScheduleMode: isExact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      _scheduledReminders = reminders;
      AppLogger.info("Scheduled ${reminders.length} weekly pull reminders");
    } catch (e) {
      AppLogger.warning("Failed to schedule weekly pull reminders", error: e);
    }
  }

  Future<bool> requestPermissions() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    return (await android.requestNotificationsPermission()) ?? true;
  }

  /// Android 14+ requires explicit user approval for exact alarms.
  Future<void> requestExactAlarmPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    final canScheduleExactly =
        await android.canScheduleExactNotifications() ?? false;
    if (!canScheduleExactly) {
      await android.requestExactAlarmsPermission();
    }
  }
}

@pragma("vm:entry-point")
void backgroundNotificationHandler(NotificationResponse response) {
  // Navigation on tap is handled by checkPendingNotificationLaunch() on foreground.
}
