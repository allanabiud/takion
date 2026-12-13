import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/utils/stored_date.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/data/common/drift/daos/subscription_dao.dart";

final activeSubscriptionsProvider =
    StreamProvider.autoDispose<List<SeriesSubscription>>((ref) {
      final dao = ref.watch(driftDatabaseProvider).subscriptionDao;
      return dao.watchActive().map(
        (rows) => rows.map((row) {
          return SeriesSubscription(
            id: row.id,
            userId: row.userId,
            metronSeriesId: row.metronSeriesId,
            metronPullListId: row.metronPullListId,
            syncStatus: row.syncStatus,
            isActive: row.isActive,
            autoAddToPullList: row.autoAddPull,
            subscribedAt: storedDate(row.subscribedAt),
            createdAt: storedDate(row.createdAt),
            updatedAt: storedDate(row.updatedAt),
          );
        }).toList(),
      );
    });

final activeSubscriptionsCountProvider = Provider<int>((ref) {
  final subscriptionsAsync = ref.watch(activeSubscriptionsProvider);
  return subscriptionsAsync.maybeWhen(
    data: (subscriptions) => subscriptions.length,
    orElse: () => 0,
  );
});

final subscribedSeriesIdsSetProvider = Provider.autoDispose<Set<int>>((ref) {
  final activeAsync = ref.watch(activeSubscriptionsProvider);
  return activeAsync.maybeWhen(
    data: (subscriptions) => subscriptions.map((s) => s.metronSeriesId).toSet(),
    orElse: () => const <int>{},
  );
});

/// A series the user is subscribed to.
class SubscribedSeries {
  const SubscribedSeries({
    required this.series,
    required this.isEnded,
    required this.isQuiet,
    this.hasName = true,
    this.nextIssue,
    this.latestIssue,
    this.syncStatus,
  });

  factory SubscribedSeries.fromRow(SubscribedSeriesRow row, DateTime today) {
    final name = row.name?.trim() ?? "";
    final status = row.status?.trim().toLowerCase() ?? "";
    final isComing = row.nextIssue != null;
    final latest = row.latestIssue?.date;
    final hasStopped =
        const {"completed", "cancelled"}.contains(status) ||
        status.isEmpty && row.yearEnd != null;
    return SubscribedSeries(
      series: SeriesList(
        id: row.id,
        name: name.isEmpty ? "Series ${row.id}" : name,
        yearBegan: row.yearBegan,
        yearEnd: row.yearEnd,
        volume: row.volume,
        issueCount: row.issueCount,
        coverImage: row.cover,
      ),
      hasName: name.isNotEmpty,
      // The last comics of a series are still on their way for a while.
      isEnded: hasStopped && !isComing,
      isQuiet:
          status.isEmpty ||
          !hasStopped &&
              !isComing &&
              (latest == null ||
                  latest.isBefore(today.subtract(const Duration(days: 60)))),
      nextIssue: row.nextIssue,
      latestIssue: row.latestIssue,
      syncStatus: row.syncStatus,
    );
  }

  final SeriesList series;
  final bool hasName;

  /// Whether it has finished or was cancelled, and nothing more is coming.
  final bool isEnded;

  /// Whether it may have ended since Metron was last asked about it.
  final bool isQuiet;

  /// The first comic that is not out yet, today's included.
  final SubscribedIssueRow? nextIssue;

  /// The newest comic that is out.
  final SubscribedIssueRow? latestIssue;
  final String? syncStatus;
}

final subscribedSeriesProvider =
    StreamProvider.autoDispose<List<SubscribedSeries>>((ref) {
      return ref
          .watch(driftDatabaseProvider)
          .subscriptionDao
          .watchSubscribedSeries()
          .map((rows) {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            return [
              for (final row in rows) SubscribedSeries.fromRow(row, today),
            ];
          });
    });

final seriesStreamProvider = StreamProvider.autoDispose
    .family<SeriesList?, int>((ref, seriesId) {
      final localCatalog = ref.watch(localCatalogRepositoryProvider);
      return localCatalog.watchSeries(seriesId);
    });
