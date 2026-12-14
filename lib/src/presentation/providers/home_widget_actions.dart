import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/presentation/features/issues/providers/issue_event_names.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/features/settings/providers/settings_provider.dart";
import "package:takion/src/presentation/providers/repository_providers.dart";

/// How long a read marked on a home screen widget stays on this device. Metron
/// cannot take a read back, so this leaves time to mark it unread in the app.
const widgetReadHoldTime = Duration(minutes: 5);

/// Marks a comic as read, as its page would, from a home screen widget. Also
/// runs in the background isolate, and never asks Metron for anything.
Future<void> markReadFromWidget(
  ProviderContainer container,
  int issueId,
) async {
  final item = await container
      .read(libraryRepositoryProvider)
      .getItemByIssueId(issueId);
  if (item?.isRead ?? false) return;

  final names = await storedIssueNames(
    container.read(driftDatabaseProvider),
    issueId,
  );
  final seriesId = item?.metronSeriesId ?? names.seriesId;
  if (seriesId == null) {
    AppLogger.warning("Comic #$issueId is not stored, so it was not marked");
    return;
  }
  // The controller only uses settings that have been loaded.
  await container.read(autoCollectOnReadProvider.future);
  await container.read(collectionDefaultFormatProvider.future);

  final provider = scrobbleIssueProvider(issueId);
  final subscription = container.listen(provider, (_, _) {});
  try {
    final controller = container.read(provider.notifier)
      ..setContext(
        ScrobbleIssueContext(
          seriesId: seriesId,
          seriesName: names.seriesName,
          issueNumber: names.issueNumber,
          imageUrl: names.imageUrl,
        ),
      );
    await controller.scrobble(
      hold: true,
      holdTime: widgetReadHoldTime,
      markAsRead: true,
      dateRead: DateTime.now().toUtc(),
    );
  } finally {
    subscription.close();
  }
}
