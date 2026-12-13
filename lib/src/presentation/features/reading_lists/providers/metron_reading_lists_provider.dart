import "package:dio/dio.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/reading_list/services/metron_list_import.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Which of Metron's lists to show, and which page of them.
typedef MetronListFilter = ({
  String name,
  String? type,
  String? source,
  int page,
});

class MetronReadingLists extends AsyncNotifier<CatalogPage<MetronReadingList>> {
  MetronReadingLists(this.filter);

  final MetronListFilter filter;

  @override
  Future<CatalogPage<MetronReadingList>> build() async {
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    final page = await _load(cancelToken: cancelToken);
    if (ref.mounted) ref.keepAliveFor(AppDurations.defaultKeepAlive);
    return page;
  }

  /// Asks Metron again, also when the page is stored.
  Future<void> refresh() async {
    final page = await _load(forceRefresh: true);
    if (ref.mounted) state = AsyncData(page);
  }

  Future<CatalogPage<MetronReadingList>> _load({
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => ref
      .read(metronRepositoryProvider)
      .searchReadingLists(
        page: filter.page,
        name: filter.name,
        listType: filter.type,
        attributionSource: filter.source,
        cancelToken: cancelToken,
        forceRefresh: forceRefresh,
      );
}

final metronReadingListsProvider = AsyncNotifierProvider.autoDispose
    .family<
      MetronReadingLists,
      CatalogPage<MetronReadingList>,
      MetronListFilter
    >(MetronReadingLists.new);

final metronReadingListDetailProvider =
    FutureProvider.family<MetronReadingListDetailData, int>((ref, id) async {
      final repository = ref.read(metronRepositoryProvider);
      final detail = await repository.getReadingListDetail(id);
      final items = await repository.getReadingListItems(id);
      return MetronReadingListDetailData(detail: detail, items: items);
    });

class MetronReadingListDetailData {
  MetronReadingListDetailData({required this.detail, required this.items});

  final MetronReadingListDetail detail;
  final List<MetronReadingListItem> items;

  /// The list as it would be in the library. Made once, so that the page does
  /// not see a different list on every build.
  late final LocalReadingList asList = readingListFromMetron(detail, items);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MetronReadingListDetailData) return false;
    if (other.detail != detail) return false;
    if (other.items.length != items.length) return false;
    for (var i = 0; i < items.length; i++) {
      if (other.items[i] != items[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(detail, Object.hashAll(items));
}

final _previewFetcherProvider = Provider<SeriesCoverFetcher>((ref) {
  final repository = ref.watch(metronRepositoryProvider);
  final fetcher = SeriesCoverFetcher(repository.fetchReadingListPreview);
  ref.onDispose(fetcher.dispose);
  return fetcher;
});

/// The first comics of a Metron list, which the list itself does not mention.
/// They are asked for once, a few lists at a time, and then kept.
final metronListPreviewProvider = StreamProvider.autoDispose
    .family<List<LocalReadingListItem>, int>((ref, listId) {
      ref.keepAliveFor(const Duration(minutes: 2));
      final fetcher = ref.watch(_previewFetcherProvider);
      final asker = Object();
      var isMissing = false;
      ref
        ..onCancel(() => fetcher.cancel(listId, asker))
        ..onResume(() {
          if (isMissing) fetcher.request(listId, asker);
        });
      return ref
          .watch(metronEntityDaoProvider)
          .watchReadingListPreview(listId)
          .map((rows) {
            isMissing = rows.isEmpty;
            if (isMissing) fetcher.request(listId, asker);
            return [
              for (final row in rows)
                LocalReadingListItem(
                  targetId: "issue-${row.issueId}",
                  isSeries: false,
                  role: ItemRole.standard,
                  isRead: false,
                  seriesName: row.seriesName,
                  issueNumber: row.number,
                  seriesId: row.seriesId,
                ),
            ];
          });
    });
