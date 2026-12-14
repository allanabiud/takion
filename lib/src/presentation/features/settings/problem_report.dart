import "dart:convert";
import "dart:io";

import "package:flutter/widgets.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:path_provider/path_provider.dart";
import "package:share_plus/share_plus.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/logging/talker_setup.dart";
import "package:takion/src/core/network/dio_client.dart";
import "package:takion/src/core/sync/sync_diagnostics.dart";
import "package:takion/src/presentation/features/settings/widgets/performance_metrics_settings.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:talker/talker.dart";

/// What someone needs to look into a problem: the versions, how syncing went,
/// and the log since the app was opened. Never holds tokens or addresses.
String buildProblemReport({
  required String version,
  required String system,
  required DateTime now,
  required String log,
  SyncDiagnostics? backup,
  Map<String, dynamic> sync = const {},
}) {
  final time = DateFormat("yyyy-MM-dd HH:mm:ss");
  final report = StringBuffer()
    ..writeln("Takion $version")
    ..writeln(system)
    ..writeln("Made ${time.format(now)}");
  if (backup != null) {
    final success = backup.lastSuccessTime;
    report
      ..writeln()
      ..writeln("Google Drive backup")
      ..writeln("Last one: ${success == null ? "none" : time.format(success)}");
    for (final entry in backup.recentAttempts) {
      report.writeln(
        [
          time.format(entry.time),
          entry.phase,
          if (entry.success) "done" else "failed: ${entry.error ?? "unknown"}",
          if (entry.elapsedMs case final ms?) "$ms ms",
        ].join("  "),
      );
    }
  }
  if (sync.isNotEmpty) {
    report
      ..writeln()
      ..writeln("Metron")
      ..writeln(const JsonEncoder.withIndent("  ").convert(sync));
  }
  report
    ..writeln()
    ..writeln("Log")
    ..writeln(log.isEmpty ? "Empty" : log);
  return LogSanitizer.sanitize(report.toString());
}

/// Opens the share sheet with a report, so the user decides who gets it.
Future<void> shareProblemReport(BuildContext context, WidgetRef ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final report = buildProblemReport(
      version: "${info.version}+${info.buildNumber}",
      system: "${Platform.operatingSystem} ${Platform.operatingSystemVersion}",
      now: DateTime.now(),
      log: talker.history.text(),
      backup: await ref.read(syncDiagnosticsProvider.future),
      sync: {
        "requests": ref.read(rateLimitInterceptorProvider).state.toJson(),
        "waiting": (await ref.read(outboxTelemetryProvider.future)).toJson(),
      },
    );
    final folder = await getTemporaryDirectory();
    final file = File("${folder.path}/takion_report.txt");
    await file.writeAsString(report);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: "Takion report"),
    );
  } catch (error) {
    AppLogger.error("Could not make a report", error: error);
    if (!context.mounted) return;
    TakionAlerts.safeError(
      context,
      error,
      userMessage: "Could not make the report",
    );
  }
}
