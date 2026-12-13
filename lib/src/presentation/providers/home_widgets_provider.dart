import "package:drift/drift.dart" show TableUpdateQuery;
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/data/common/services/home_widgets_writer.dart";
import "package:takion/src/presentation/features/library/providers/stats_debounce.dart";
import "package:takion/src/presentation/providers/appearance_provider.dart";
import "package:takion/src/presentation/providers/home_widget_actions.dart";
import "package:takion/src/presentation/providers/theme_provider.dart";

const _channel = MethodChannel("takion/home_widgets");

final _writerProvider = Provider<HomeWidgetsWriter>(
  (ref) => HomeWidgetsWriter(ref.watch(driftDatabaseProvider)),
);

HomeWidgetColors _colorsOf(ThemeData theme) {
  final colors = theme.colorScheme;
  return (
    surface: colors.surfaceContainer,
    text: colors.onSurface,
    quietText: colors.onSurfaceVariant,
    accent: colors.primary,
    onAccent: colors.onPrimary,
    empty: colors.surfaceContainerHighest,
    blank: colors.secondaryContainer,
    onBlank: colors.onSecondaryContainer,
  );
}

/// The app's colors, or only the light or dark ones if that is chosen.
final _colorsProvider = Provider((ref) {
  final themes = ref.watch(appThemesProvider);
  final mode = ref.watch(
    themeProvider.select((settings) => settings.value?.themeMode),
  );
  return (
    day: _colorsOf(mode == ThemeMode.dark ? themes.dark : themes.light),
    night: _colorsOf(mode == ThemeMode.light ? themes.light : themes.dark),
  );
});

/// Keeps the widgets on the phone's home screen up to date while the app runs.
final homeWidgetsProvider = Provider<void>((ref) {
  final db = ref.watch(driftDatabaseProvider);
  final writer = ref.watch(_writerProvider);
  // A sync changes many rows in a short time.
  final debounced = DebouncedWorker(delay: const Duration(seconds: 2));

  // One at a time, as they write the same files.
  var last = Future<void>.value();
  Future<void> update(Future<bool> Function() write) =>
      last = last.then((_) async {
        try {
          if (await write()) await _channel.invokeMethod<void>("update");
        } catch (error) {
          AppLogger.warning("Home screen widgets not updated", error: error);
        }
      });

  final changes = db
      .tableUpdates(
        TableUpdateQuery.onAllTables({
          db.libraryItems,
          db.libraryReadLogs,
          db.pullListEntries,
          db.seriesSubscriptions,
          db.metronIssues,
        }),
      )
      .listen((_) => debounced.schedule(() => update(writer.write)));
  debounced.schedule(() => update(writer.write));

  // "Mark as read" on a widget while the app runs. Without an answer the
  // widget lets the background isolate do it.
  _channel.setMethodCallHandler((call) async {
    if (call.method != "markRead") throw MissingPluginException();
    await markReadFromWidget(ref.container, call.arguments as int);
    await update(() async {
      await writer.write();
      return true;
    });
    return null;
  });

  ref.listen(
    _colorsProvider,
    (_, colors) =>
        update(() => writer.writeColors(day: colors.day, night: colors.night)),
    fireImmediately: true,
  );

  ref.onDispose(() {
    _channel.setMethodCallHandler(null);
    changes.cancel();
    debounced.cancel();
  });
});
