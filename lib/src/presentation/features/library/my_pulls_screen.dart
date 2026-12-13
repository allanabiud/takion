import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class MyPullsScreen extends ConsumerWidget {
  const MyPullsScreen({super.key});

  /// Takes issues off the pull list. Metron keeps whole series, so this stays
  /// on the phone and the series stays subscribed.
  Future<bool> _skip(
    BuildContext context,
    WidgetRef ref,
    List<IssueList> issues,
  ) async {
    final pulls = ref.read(pullListRepositoryProvider);
    final db = ref.read(driftDatabaseProvider);
    final before = <int, PullListEntryStatus?>{};
    try {
      await db.transaction(() async {
        for (final issue in issues) {
          final id = issue.id;
          final seriesId = issue.series?.id;
          if (id == null || seriesId == null) continue;
          final entry = await pulls.getEntryByIssueId(id);
          before[id] = entry?.entryStatus;
          if (entry == null) {
            await pulls.upsertManualEntry(
              metronSeriesId: seriesId,
              metronIssueId: id,
              releaseDate: issue.storeDate,
              entryStatus: PullListEntryStatus.skipped,
            );
          } else {
            await pulls.updateEntryStatus(
              metronIssueId: id,
              status: PullListEntryStatus.skipped,
            );
          }
        }
      });
    } catch (error) {
      if (context.mounted) {
        TakionAlerts.safeError(
          context,
          error,
          userMessage: "Could not skip these comics",
        );
      }
      return false;
    }
    if (!context.mounted) return true;
    TakionAlerts.infoWithUndo(
      context,
      before.length == 1
          ? "1 comic skipped. Its series stays subscribed."
          : "${before.length} comics skipped. Their series stay subscribed.",
      actionLabel: "Undo",
      onUndo: () => db.transaction(() async {
        for (final MapEntry(key: id, value: status) in before.entries) {
          if (status == null) {
            await pulls.deleteEntryByIssueId(id);
          } else {
            await pulls.updateEntryStatus(metronIssueId: id, status: status);
          }
        }
      }),
    );
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = pullsIssuesForWeekProvider(
      ref.watch(selectedWeekProvider),
    );
    return PagedIssueListScaffold(
      title: "My pulls",
      issuesAsync: ref.watch(provider),
      sortContext: SortPreferenceContext.releasesMyPulls,
      emptyMessage: "No pulls this week.",
      emptyIcon: Icons.shopping_bag_outlined,
      onRefresh: () => ref.refresh(provider.future),
      onSkip: (issues) => _skip(context, ref, issues),
    );
  }
}
