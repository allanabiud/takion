import "dart:async";
import "dart:developer";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/date_symbol_data_local.dart";
import "package:takion/src/core/cache/cache_header_store.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/logging/talker_setup.dart";
import "package:takion/src/core/notifications/notification_service.dart";
import "package:takion/src/core/notifications/weekly_pull_reminders.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/core/network/dio_client.dart";

import "package:takion/src/core/sync/periodic_sync_manager.dart";
import "package:takion/src/presentation/providers/appearance_provider.dart";
import "package:takion/src/presentation/providers/theme_provider.dart";

Future<void> bootstrap(FutureOr<Widget> Function() builder) async {
  FlutterError.onError = (details) {
    talker.handle(details.exception, details.stack);
    log(details.exceptionAsString(), stackTrace: details.stack);
  };

  WidgetsFlutterBinding.ensureInitialized();

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      "lucide",
    ], await rootBundle.loadString("assets/fonts/Lucide-LICENSE.txt"));
  });

  await initializeDateFormatting();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await initLocalTimeZone();
  await NotificationService.instance.init();
  await PeriodicSyncManager.instance.init();

  PaintingBinding.instance.imageCache.maximumSizeBytes = 120 * 1024 * 1024;
  PaintingBinding.instance.imageCache.maximumSize = 1000;

  final db = AppDatabase();
  final cacheHeaderStore = CacheHeaderStore();
  await cacheHeaderStore.init(db);

  // Defer non-critical startup sync check and legacy cache pruning post-first-frame
  unawaited(() async {
    try {
      final metronToken = await db.settingsDao.getString("metron_api_token");
      if (metronToken != null && metronToken.trim().isNotEmpty) {
        await PeriodicSyncManager.instance.scheduleMetronSync(database: db);
      }
      await db.syncMetaDao.deleteByPrefix("cache_headers:");
    } catch (e, st) {
      AppLogger.warning(
        "Deferred bootstrap tasks failed",
        error: e,
        stackTrace: st,
      );
    }
  }());

  final container = ProviderContainer(
    overrides: [
      driftDatabaseProvider.overrideWithValue(db),
      cacheHeaderStoreProvider.overrideWithValue(cacheHeaderStore),
    ],
  );
  await _loadAppearance(container);

  runApp(
    UncontrolledProviderScope(container: container, child: await builder()),
  );
}

/// Reads the saved theme before the first frame, so the app does not open in
/// the default colors and then change.
Future<void> _loadAppearance(ProviderContainer container) async {
  container.listen(themeProvider, (_, _) {});
  try {
    await Future.wait([
      container.read(themeProvider.future),
      container.read(accentProvider.future),
      container.read(wallpaperColorsProvider.future),
    ]).timeout(const Duration(seconds: 2));
  } catch (e, st) {
    AppLogger.warning("Appearance not loaded", error: e, stackTrace: st);
  }
}
