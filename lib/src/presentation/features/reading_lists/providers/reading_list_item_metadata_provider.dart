import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

extension ReadingListItemIds on LocalReadingListItem {
  /// The Metron ID of the issue or series, or 0 if it has none.
  int get metronId =>
      int.tryParse(targetId.replaceAll(RegExp(r"^.*-"), "")) ?? 0;

  bool get hasName => seriesName?.trim().isNotEmpty ?? false;

  ReadingListItemKey get metadataKey =>
      (id: metronId, isSeries: isSeries, isNamed: hasName);
}

typedef ReadingListItemKey = ({int id, bool isSeries, bool isNamed});

final _seriesDetailsFetcherProvider = Provider<SeriesCoverFetcher>((ref) {
  final repository = ref.watch(metronRepositoryProvider);
  final fetcher = SeriesCoverFetcher(repository.getSeriesDetails);
  ref.onDispose(fetcher.dispose);
  return fetcher;
});

/// What is stored about the [IssueDetails] or [SeriesDetails] of an item, kept
/// up to date. Metron is only asked about items that came without a name.
final readingListItemMetadataProvider = StreamProvider.autoDispose
    .family<Object?, ReadingListItemKey>((ref, key) {
      if (key.id <= 0) return Stream.value(null);
      final catalog = ref.watch(localCatalogRepositoryProvider);
      final Stream<Object?> stored = key.isSeries
          ? catalog.watchSeriesDetails(key.id)
          : catalog.watchIssueDetails(key.id);
      if (key.isNamed) return stored;

      final fetcher = ref.watch(
        key.isSeries
            ? _seriesDetailsFetcherProvider
            : issueDetailsFetcherProvider,
      );
      final asker = Object();
      ref.onCancel(() => fetcher.cancel(key.id, asker));
      return stored.map((details) {
        final name = switch (details) {
          IssueDetails(:final series) => series?.name ?? "",
          SeriesDetails(:final name) => name,
          _ => "",
        };
        if (name.trim().isEmpty) {
          AppLogger.debug("Reading list item ${key.id} has no name yet");
          fetcher.request(key.id, asker);
        }
        return details;
      });
    });
