abstract class SettingsKeys {
  static const String metronApiToken = "metron_api_token";
  static const String metronSyncRandomOffsetMinutes =
      "metron_sync_random_offset_minutes";
  static const String metronSyncFrequencyHours = "metron_sync_frequency_hours";
  static const String storageCleanedAt = "storage_cleaned_at";
  static const String hasSeenOnboarding = "has_seen_onboarding";
  static const String driveSyncEnabled = "drive_sync_enabled";
  static const String driveSyncEmail = "drive_sync_email";
  static const String driveSyncInterval = "drive_sync_interval";
  static const String driveSyncIntervalEnabled = "drive_sync_interval_enabled";
  static const String driveAutoBackupOnRestart = "drive_auto_backup_on_restart";

  static const String themeMode = "theme_mode";
  static const String darkIsTrueBlack = "dark_is_true_black";
  static const String compactSpacing = "compact_spacing";
  static const String homeSections = "home_sections";
  static const String accentScheme = "accent_scheme";

  static const String sortPreferences = "sort_preferences";
  static const String groupByPublisher = "group_by_publisher";
  static const String searchHistory = "search_history";
  static const String searchTarget = "search_target";
  static const String seriesIssuesAsGrid = "series_issues_as_grid";
  static const String listsAsCovers = "lists_as_covers";
  static const String readingGoalTarget = "reading_goal_target";
  static const String readingGoalPeriod = "reading_goal_period";
  static const String weeklyPullNotificationsEnabled =
      "weekly_pull_notifications_enabled";
  static const String weeklyPullNotificationDay =
      "weekly_pull_notification_day";
  static const String lastSeenChangelogVersion = "last_seen_changelog_version";
}
