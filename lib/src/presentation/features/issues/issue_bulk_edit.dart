import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/issue_undo_service.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";

/// Runs [edit] on several issues at once, then offers to undo all of it.
///
/// The changes are held back from Metron for as long as Undo is offered.
/// [edit] returns how many issues it changed. Returns false if it failed.
Future<bool> editIssuesWithUndo({
  required BuildContext context,
  required ProviderContainer container,
  required Iterable<int> issueIds,
  required Future<int> Function() edit,
  required String Function(int count) message,
}) async {
  final undo = container.read(issueUndoServiceProvider);
  final ids = issueIds.toSet();
  try {
    final (count, before) = await container
        .read(driftDatabaseProvider)
        .transaction(() async {
          final before = <IssueSnapshot>[
            for (final id in ids) await undo.capture(id),
          ];
          final count = await edit();
          for (final id in ids) {
            await undo.hold(id);
          }
          return (count, before);
        });
    if (!context.mounted) return true;
    if (count == 0) {
      TakionAlerts.info(context, "Nothing to change");
      return true;
    }
    HapticFeedback.mediumImpact();
    TakionAlerts.successWithUndo(
      context,
      message(count),
      actionLabel: "Undo",
      onUndo: () async {
        var restored = true;
        for (final snapshot in before) {
          restored = await undo.restore(snapshot) && restored;
        }
        if (!restored && context.mounted) {
          TakionAlerts.info(
            context,
            "Some changes were already sent to Metron and stay",
          );
        }
      },
    );
    return true;
  } catch (error) {
    if (context.mounted) {
      TakionAlerts.safeError(
        context,
        error,
        userMessage: "Could not save the changes",
      );
    }
    return false;
  }
}

/// Changes one issue for [editIssuesWithUndo], in the same way as its own page
/// does. Throws if that fails, which leaves nothing half done: the whole edit
/// is one transaction.
Future<void> editIssue(
  ProviderContainer container,
  int issueId,
  ScrobbleIssueContext issueContext,
  Future<void> Function(ScrobbleIssueController editor) edit,
) async {
  final provider = scrobbleIssueProvider(issueId);
  final saving = container.listen(provider, (_, _) {});
  try {
    await edit(container.read(provider.notifier)..setContext(issueContext));
    final error = container.read(provider).error;
    if (error != null) throw StateError("$error");
  } finally {
    saving.close();
  }
}

/// What can be done to several issues in a list.
enum IssueBulkAction { collect, read }

/// Collects or marks as read every one of [issues] that is not yet.
Future<bool> applyToIssues({
  required BuildContext context,
  required WidgetRef ref,
  required List<IssueList> issues,
  required IssueBulkAction action,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final known = [
    for (final issue in issues)
      if (issue.id != null && issue.series?.id != null) issue,
  ];
  return editIssuesWithUndo(
    context: context,
    container: container,
    issueIds: [for (final issue in known) issue.id!],
    edit: () async {
      final library = container.read(libraryRepositoryProvider);
      var count = 0;
      for (final issue in known) {
        final id = issue.id!;
        final item = await library.getItemByIssueId(id);
        final isDone = switch (action) {
          IssueBulkAction.collect =>
            item?.ownershipStatus == LibraryOwnershipStatus.owned,
          IssueBulkAction.read => item?.isRead ?? false,
        };
        if (isDone) continue;

        await editIssue(
          container,
          id,
          ScrobbleIssueContext(
            seriesId: issue.series?.id,
            seriesName: issue.series?.name,
            issueNumber: issue.number,
            imageUrl: issue.image,
          ),
          (editor) => editor.scrobble(
            addToCollection: action == IssueBulkAction.collect ? true : null,
            markAsRead: action == IssueBulkAction.read ? true : null,
          ),
        );
        count++;
      }
      return count;
    },
    message: (count) {
      final comics = count == 1 ? "1 comic" : "$count comics";
      return switch (action) {
        IssueBulkAction.collect => "$comics added to your collection",
        IssueBulkAction.read => "$comics marked as read",
      };
    },
  );
}
