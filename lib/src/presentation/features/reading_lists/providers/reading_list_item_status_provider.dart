import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/series/providers/all_series_issues_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_completion_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

typedef ReadingListProgress = ({int readCount, int totalCount});

/// Whether as many issues of a series are read as it is known to have. Only
/// looks at what is stored.
final isSeriesReadProvider = Provider.autoDispose.family<bool, int>((ref, id) {
  final read = ref.watch(
    seriesProgressProvider.select((all) => all.value?[id]?.read ?? 0),
  );
  if (read == 0) return false;
  final details = ref
      .watch(
        readingListItemMetadataProvider((
          id: id,
          isSeries: true,
          isNamed: true,
        )),
      )
      .value;
  final count = details is SeriesDetails ? details.issueCount ?? 0 : 0;
  return count > 0 && read >= count;
});

final readingListItemIsReadProvider = Provider.autoDispose
    .family<bool, LocalReadingListItem>((ref, item) {
      if (item.isSeries) return ref.watch(isSeriesReadProvider(item.metronId));
      return ref.watch(
        collectionIssueStatusMapProvider.select((statuses) {
          final map = statuses.value;
          if (map == null) return item.isRead;
          return map[item.metronId]?.isRead ?? false;
        }),
      );
    });

/// How many comics of a list are read. Lists can be long, so their comics are
/// counted in one go rather than watched one by one.
final readingListProgressProvider = Provider.autoDispose
    .family<ReadingListProgress, LocalReadingList>((ref, list) {
      final readIssues = ref.watch(
        collectionIssueStatusMapProvider.select((statuses) {
          final map = statuses.value;
          return list.items
              .where(
                (item) =>
                    !item.isSeries &&
                    (map == null
                        ? item.isRead
                        : map[item.metronId]?.isRead ?? false),
              )
              .length;
        }),
      );
      var readSeries = 0;
      for (final item in list.items) {
        if (item.isSeries && ref.watch(isSeriesReadProvider(item.metronId))) {
          readSeries++;
        }
      }
      return (
        readCount: readIssues + readSeries,
        totalCount: list.items.length,
      );
    });

/// Whether every issue of a series has been read, after marking one of them.
final seriesAllIssuesReadProvider = FutureProvider.autoDispose
    .family<bool, int>((ref, seriesId) async {
      final db = ref.watch(driftDatabaseProvider);
      final read = {
        for (final item in await db.libraryItemDao.getBySeriesId(seriesId))
          if (item.isRead) item.metronIssueId,
      };
      final count = (await db.metronEntityDao.getSeries(seriesId))?.issueCount;
      // Only ask Metron for the issues when the numbers already match.
      if (count == null || count == 0 || read.length < count) return false;

      final issues = await ref
          .watch(catalogRepositoryProvider)
          .getAllSeriesIssues(seriesId);
      return issues.isNotEmpty &&
          issues.every((issue) => read.contains(issue.id));
    });
