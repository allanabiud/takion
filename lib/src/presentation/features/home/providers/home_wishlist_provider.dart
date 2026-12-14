import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/issue_strip.dart";

/// The comics on the wishlist that have come out, newest first.
final homeWishlistProvider = StreamProvider.autoDispose<List<IssueList>>(
  (ref) => ref.watch(driftDatabaseProvider).wishlistDao.watchAll().map((items) {
    final now = DateTime.now();
    final released = [
      for (final item in items)
        if (item.storeDate ?? item.coverDate case final date?
            when !date.isAfter(now))
          (item: item, date: date),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return [
      for (final (:item, date: _) in released.take(IssueStrip.maxIssues))
        IssueList(
          id: item.issueId,
          name: "${item.seriesName} #${item.issueNumber}",
          number: item.issueNumber,
          series: Series(
            id: item.seriesId,
            name: item.seriesName,
            volume: item.seriesVolume ?? 1,
            yearBegan: item.seriesYearBegan ?? 0,
          ),
          coverDate: item.coverDate,
          storeDate: item.storeDate,
          image: item.imageUrl,
          modified: item.modified,
        ),
    ];
  }),
);
