import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/features/series/providers/all_series_issues_provider.dart";

/// Exposes the complete series response instead of a reduced database row.
final seriesDetailsProvider = FutureProvider.autoDispose
    .family<SeriesDetails, int>((ref, id) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      final series = await ref
          .watch(metronRepositoryProvider)
          .getSeriesDetails(id);

      timer = Timer(const Duration(minutes: 5), link.close);
      return series;
    });

/// Full response for the detail screen, where associated series/genres must not be dropped by normalization.
final seriesFullDetailsProvider = FutureProvider.autoDispose
    .family<SeriesDetails, int>((ref, id) async {
      final link = ref.keepAlive();
      Timer? timer;
      ref.onDispose(() => timer?.cancel());

      final series = await ref
          .watch(metronRepositoryProvider)
          .getSeriesDetails(id);

      timer = Timer(const Duration(minutes: 5), link.close);
      return series;
    });

/// The issues of a series that are not in the library, neither owned nor
/// read, as [SeriesShelf] counts them. Worked out on the device from the
/// series' stored issue list, rather than with Metron's list of missing
/// issues, which is asked for again on each visit and goes by what Metron has.
final seriesMissingIssuesProvider = Provider.autoDispose
    .family<AsyncValue<List<IssueList>>, int>((ref, seriesId) {
      final all = ref.watch(allSeriesIssuesProvider(seriesId));
      final inLibrary = ref
          .watch(seriesCollectionItemsProvider(seriesId))
          .whenData(
            (items) => {
              for (final item in items)
                if (item.issueId > 0 &&
                    (item.isRead ||
                        item.ownershipStatus == LibraryOwnershipStatus.owned))
                  item.issueId,
            },
          );
      return switch ((all, inLibrary)) {
        (AsyncData(value: final issues), AsyncData(value: final known)) =>
          AsyncData([
            for (final issue in issues)
              if (issue.id case final id? when !known.contains(id)) issue,
          ]),
        (AsyncError(:final error, :final stackTrace), _) ||
        (
          _,
          AsyncError(:final error, :final stackTrace),
        ) => AsyncError(error, stackTrace),
        _ => const AsyncLoading(),
      };
    });

/// Reads every page of a series' issues from Metron again.
Future<void> refreshAllSeriesIssues(WidgetRef ref, int seriesId) async {
  await ref
      .read(catalogRepositoryProvider)
      .getAllSeriesIssues(seriesId, forceRefresh: true);
  ref.invalidate(allSeriesIssuesProvider(seriesId));
}
