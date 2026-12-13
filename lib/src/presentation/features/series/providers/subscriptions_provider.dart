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
  });

  factory SubscribedSeries.fromRow(SubscribedSeriesRow row, DateTime today) {
    final name = row.name?.trim() ?? "";
    final status = row.status?.trim().toLowerCase() ?? "";
    final lastDate = row.lastDate;
    final isComing = lastDate != null && !lastDate.isBefore(today);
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
      ),
      hasName: name.isNotEmpty,
      // The last comics of a series are still on their way for a while.
      isEnded: hasStopped && !isComing,
      isQuiet:
          status.isEmpty ||
          !hasStopped &&
              (lastDate == null ||
                  lastDate.isBefore(today.subtract(const Duration(days: 60)))),
    );
  }

  final SeriesList series;
  final bool hasName;

  /// Whether it has finished or was cancelled, and nothing more is coming.
  final bool isEnded;

  /// Whether it may have ended since Metron was last asked about it.
  final bool isQuiet;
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

class SubscriptionSeriesCardData {
  const SubscriptionSeriesCardData({
    this.mostRecentIssueImage,
    this.nextIssueDate,
    this.seriesName,
  });

  final String? mostRecentIssueImage;
  final DateTime? nextIssueDate;
  final String? seriesName;
}

final seriesStreamProvider = StreamProvider.autoDispose
    .family<SeriesList?, int>((ref, seriesId) {
      final localCatalog = ref.watch(localCatalogRepositoryProvider);
      return localCatalog.watchSeries(seriesId);
    });

/// Reads a subscription's cover, series name, and next release purely from the local cache (no network).
final subscriptionSeriesCardProvider =
    StreamProvider.family<SubscriptionSeriesCardData?, int>((ref, seriesId) {
      ref.keepAlive();
      final localCatalog = ref.watch(localCatalogRepositoryProvider);
      final seriesAsync = ref.watch(seriesStreamProvider(seriesId));
      final seriesName = seriesAsync.value?.name;

      return localCatalog.watchIssuesBySeries(seriesId).map((issues) {
        String? nextIssueImage;
        DateTime? nextIssueDate;
        String? mostRecentPublishedImage;
        String? latestAnyImage;

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        for (final issue in issues) {
          final imageUrl = issue.imageUrl?.trim();
          final hasImage = imageUrl != null && imageUrl.isNotEmpty;
          if (latestAnyImage == null && hasImage) {
            latestAnyImage = imageUrl;
          }

          final releaseDate = issue.storeDate ?? issue.coverDate;
          if (releaseDate == null) {
            if (mostRecentPublishedImage == null && hasImage) {
              mostRecentPublishedImage = imageUrl;
            }
            continue;
          }

          final day = DateTime(
            releaseDate.year,
            releaseDate.month,
            releaseDate.day,
          );

          if (day.isBefore(today)) {
            if (mostRecentPublishedImage == null && hasImage) {
              mostRecentPublishedImage = imageUrl;
            }
          } else {
            if (nextIssueDate == null || day.isBefore(nextIssueDate)) {
              nextIssueDate = day;
              nextIssueImage = hasImage ? imageUrl : null;
            }
          }
        }

        final effectiveImage =
            nextIssueImage ?? mostRecentPublishedImage ?? latestAnyImage;

        return SubscriptionSeriesCardData(
          mostRecentIssueImage: effectiveImage,
          nextIssueDate: nextIssueDate,
          seriesName: seriesName,
        );
      });
    });
