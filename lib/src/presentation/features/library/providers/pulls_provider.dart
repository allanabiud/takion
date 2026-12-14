import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";

DateTime weekStart(DateTime date) {
  final normalized = DateTime(date.year, date.month, date.day);
  final offset = normalized.weekday % 7;
  return normalized.subtract(Duration(days: offset));
}

DateTime weekEnd(DateTime date) => weekStart(date).add(const Duration(days: 6));

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// The status of every pull list entry, by Metron issue ID.
final _pullStatusesProvider = StreamProvider<Map<int, String>>(
  (ref) => ref.watch(driftDatabaseProvider).pullListDao.watchStatusByIssueId(),
);

typedef IssuePullArgs = ({int issueId, int? seriesId, DateTime? releaseDate});

/// Whether the user is pulling an issue: it is on the pull list, or it is a
/// release from this week on of a series they subscribe to. Skipped issues and
/// back issues do not count.
final issueIsPulledProvider = Provider.autoDispose.family<bool, IssuePullArgs>((
  ref,
  args,
) {
  final status = ref.watch(
    _pullStatusesProvider.select((statuses) => statuses.value?[args.issueId]),
  );
  if (status != null) return status != PullListEntryStatus.skipped.name;

  final seriesId = args.seriesId;
  final releaseDate = args.releaseDate;
  if (seriesId == null || releaseDate == null) return false;
  if (dateOnly(releaseDate).isBefore(weekStart(DateTime.now()))) return false;
  return ref.watch(
    subscribedSeriesIdsSetProvider.select((ids) => ids.contains(seriesId)),
  );
});

final seriesSubscriptionProvider =
    StreamProvider.family<SeriesSubscription?, int>((ref, seriesId) {
      final repository = ref.watch(subscriptionRepositoryProvider);
      return repository.watchSubscriptionBySeriesId(seriesId);
    });

/// Issues on the pull list, and ones the user skipped, in the week of a date.
class WeekPullEntries {
  const WeekPullEntries({required this.pulled, required this.skipped});

  final Set<int> pulled;
  final Set<int> skipped;

  @override
  bool operator ==(Object other) =>
      other is WeekPullEntries &&
      setEquals(other.pulled, pulled) &&
      setEquals(other.skipped, skipped);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(pulled),
    Object.hashAllUnordered(skipped),
  );
}

final pullListEntriesForWeekProvider = StreamProvider.autoDispose
    .family<WeekPullEntries, DateTime>((ref, date) {
      final dao = ref.watch(driftDatabaseProvider).pullListDao;
      return dao
          .watchEntries(fromDate: weekStart(date), toDate: weekEnd(date))
          .map((rows) {
            Set<int> withStatus(PullListEntryStatus status) => {
              for (final row in rows)
                if (row.entryStatus == status.name) row.metronIssueId,
            };
            return WeekPullEntries(
              pulled: withStatus(PullListEntryStatus.upcoming),
              skipped: withStatus(PullListEntryStatus.skipped),
            );
          })
          // A sync rewrites many rows. Only a real change reloads the week.
          .distinct();
    });

final pullsIssuesForWeekProvider = FutureProvider.autoDispose
    .family<List<IssueList>, DateTime>((ref, date) async {
      final entriesFuture = ref.watch(
        pullListEntriesForWeekProvider(date).future,
      );
      final subscriptionsFuture = ref.watch(activeSubscriptionsProvider.future);
      final weeklyIssues = await ref.watch(weeklyReleasesProvider(date).future);
      final entries = await entriesFuture;
      final subscriptions = await subscriptionsFuture;
      final subscribedSeriesIds = {
        for (final subscription in subscriptions) subscription.metronSeriesId,
      };

      return [
        for (final issue in weeklyIssues)
          if (issue.id case final issueId?)
            if (entries.pulled.contains(issueId) ||
                (subscribedSeriesIds.contains(issue.series?.id) &&
                    !entries.skipped.contains(issueId)))
              issue,
      ];
    });

final currentWeekPullsProvider = FutureProvider.autoDispose<List<IssueList>>((
  ref,
) async {
  final pulls = await ref.watch(
    pullsIssuesForWeekProvider(dateOnly(DateTime.now())).future,
  );
  return pulls;
});

final currentWeekPullsCountProvider = Provider<int>((ref) {
  final pullsAsync = ref.watch(currentWeekPullsProvider);
  return pullsAsync.maybeWhen(data: (pulls) => pulls.length, orElse: () => 0);
});
