import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_my_details_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// When the user read a comic.
enum ReadWhen {
  today("Today", Icons.today_outlined),
  picked("Pick a date", Icons.edit_calendar_outlined),
  unknown("I don't remember", Icons.help_outline);

  const ReadWhen(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Asks for the day of a read. Returns noon of that day, or now for today.
Future<DateTime?> pickReadDate(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final first = DateTime(1900);
  final start = initial?.toLocal() ?? now;
  final day = await showDatePicker(
    context: context,
    initialDate: start.isAfter(now) || start.isBefore(first) ? now : start,
    firstDate: first,
    lastDate: now,
  );
  if (day == null) return null;
  return DateUtils.isSameDay(day, now)
      ? DateTime.now()
      : DateTime(day.year, day.month, day.day, 12);
}

/// Opens the choices for the date of the last read, or the list of reads when
/// there are several.
Future<void> showReadDates(BuildContext context, int issueId) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final data = await container.read(issueMyDetailsProvider(issueId).future);
  if (!context.mounted || !(data.item?.isRead ?? false)) return;
  if (data.readLogs.length > 1) {
    await _showReads(context, issueId);
  } else {
    final log = data.readLogs.firstOrNull;
    await _showReadDateChoices(
      context,
      issueId,
      logId: log?.id,
      date: log?.readAt ?? data.item?.firstReadAt,
      isOnlyRead: true,
    );
  }
}

Future<void> _showReadDateChoices(
  BuildContext context,
  int issueId, {
  required String? logId,
  required DateTime? date,
  required bool isOnlyRead,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final choice = await TakionBottomSheet.show<({ReadWhen? when})>(
    context: context,
    title: "When did you read it?",
    child: Builder(
      builder: (context) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetRows(
              children: [
                for (final when in ReadWhen.values)
                  // One of several reads is deleted instead.
                  if (isOnlyRead || when != ReadWhen.unknown)
                    SettingsRow(
                      icon: when.icon,
                      title: when.label,
                      onTap: () => Navigator.of(context).pop((when: when)),
                    ),
              ],
            ),
            if (isOnlyRead) ...[
              const VGap(16),
              _LogAnotherButton(
                onPressed: () => Navigator.of(context).pop((when: null)),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;

  final DateTime? to;
  switch (choice.when) {
    case null:
      return _logAnother(context, issueId);
    case ReadWhen.today:
      to = DateTime.now();
    case ReadWhen.picked:
      to = await pickReadDate(context, initial: date);
      if (to == null) return;
    case ReadWhen.unknown:
      to = null;
  }
  if (to == null ? date == null : DateUtils.isSameDay(to, date?.toLocal())) {
    return;
  }
  if (context.mounted) await _change(context, container, issueId, logId, to);
}

Future<void> _change(
  BuildContext context,
  ProviderContainer container,
  int issueId,
  String? logId,
  DateTime? to,
) async {
  final provider = issueMyDetailsControllerProvider(issueId);
  final saving = container.listen(provider, (_, _) {});
  final wasSent = await container
      .read(provider.notifier)
      .changeReadDate(readLogId: logId, to: to?.toUtc());
  final error = container.read(provider).error;
  saving.close();
  if (!context.mounted) return;
  if (error != null) {
    TakionAlerts.safeError(
      context,
      error,
      userMessage: "Could not change the date",
    );
  } else if (wasSent) {
    TakionAlerts.info(context, "Changed here. Metron keeps the old date too.");
  }
}

Future<void> _logAnother(BuildContext context, int issueId) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final date = await pickReadDate(context);
  if (date == null) return;
  final provider = issueMyDetailsControllerProvider(issueId);
  final saving = container.listen(provider, (_, _) {});
  await container.read(provider.notifier).addReadLogAt(date);
  final error = container.read(provider).error;
  saving.close();
  if (error != null && context.mounted) {
    TakionAlerts.safeError(
      context,
      error,
      userMessage: "Could not log the read",
    );
  }
}

Future<void> _showReads(BuildContext context, int issueId) {
  return TakionBottomSheet.show<void>(
    context: context,
    title: "Reading history",
    child: Consumer(
      builder: (context, ref, _) {
        final data = ref.watch(issueMyDetailsProvider(issueId)).value;
        final logs = [...?data?.readLogs]
          ..sort((a, b) => b.readAt.compareTo(a.readAt));
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: logs.length,
                itemBuilder: (context, index) => GroupedSurface(
                  isFirst: index == 0,
                  isLast: index == logs.length - 1,
                  horizontalMargin: 0,
                  color: SheetRows.color(context),
                  child: _buildRead(context, issueId, logs, index),
                ),
              ),
            ),
            const VGap(16),
            _LogAnotherButton(onPressed: () => _logAnother(context, issueId)),
          ],
        );
      },
    ),
  );
}

Widget _buildRead(
  BuildContext context,
  int issueId,
  List<LibraryReadLog> logs,
  int index,
) {
  final log = logs[index];
  final notes = log.notes?.trim() ?? "";
  final isOnlyRead = logs.length == 1;
  return SettingsRow(
    icon: Icons.check_circle_outline,
    title: DateFormatter.comicDate(log.readAt.toLocal()),
    subtitle: notes.isEmpty ? null : notes,
    onTap: () => _showReadDateChoices(
      context,
      issueId,
      logId: log.id,
      date: log.readAt,
      isOnlyRead: isOnlyRead,
    ),
    // The last one left is taken back with the Read button.
    trailing: isOnlyRead
        ? null
        : IconButton(
            tooltip: "Delete this read",
            onPressed: () => _change(
              context,
              ProviderScope.containerOf(context, listen: false),
              issueId,
              log.id,
              null,
            ),
            icon: const Icon(Icons.delete_outline),
          ),
  );
}

class _LogAnotherButton extends StatelessWidget {
  const _LogAnotherButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    onPressed: onPressed,
    icon: const Icon(Icons.add, size: 18, weight: 700),
    label: const Text(
      "Log another read",
      style: TextStyle(fontWeight: FontWeight.bold),
    ),
  );
}
