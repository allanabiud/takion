import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/reading_list/services/metron_list_import.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/providers/providers.dart";

final metronReadingListsProvider =
    FutureProvider.family<List<MetronReadingList>, MetronReadingListFilter>((
      ref,
      filter,
    ) async {
      final repository = ref.read(metronRepositoryProvider);
      final page = await repository.searchReadingLists(
        page: filter.page,
        name: filter.name,
        listType: filter.listType,
        attributionSource: filter.attributionSource,
        publisher: filter.publisher,
      );
      return page.results;
    });

final metronReadingListBrowseProvider =
    FutureProvider.family<
      BrowsePagedData<MetronReadingList>,
      MetronReadingListFilter
    >((ref, filter) async {
      final repository = ref.read(metronRepositoryProvider);
      final page = await repository.searchReadingLists(
        page: filter.page,
        name: filter.name,
        listType: filter.listType,
        attributionSource: filter.attributionSource,
        publisher: filter.publisher,
      );
      return BrowsePagedData(
        results: page.results,
        count: page.count,
        currentPage: filter.page,
        hasPrevious: page.hasPrevious,
        hasNext: page.hasNext,
        previousPage: page.previousPage,
        nextPage: page.nextPage,
      );
    });

class MetronReadingListFilter {
  const MetronReadingListFilter({
    this.page = 1,
    this.name,
    this.listType,
    this.attributionSource,
    this.publisher,
  });

  final int page;
  final String? name;
  final String? listType;
  final String? attributionSource;
  final String? publisher;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MetronReadingListFilter &&
        other.page == page &&
        other.name == name &&
        other.listType == listType &&
        other.attributionSource == attributionSource &&
        other.publisher == publisher;
  }

  @override
  int get hashCode =>
      Object.hash(page, name, listType, attributionSource, publisher);

  MetronReadingListFilter copyWith({
    int? page,
    String? name,
    String? listType,
    String? attributionSource,
    String? publisher,
  }) {
    return MetronReadingListFilter(
      page: page ?? this.page,
      name: name ?? this.name,
      listType: listType ?? this.listType,
      attributionSource: attributionSource ?? this.attributionSource,
      publisher: publisher ?? this.publisher,
    );
  }

  MetronReadingListFilter resetPage() {
    return copyWith(page: 1);
  }

  MetronReadingListFilter nextPage() {
    return copyWith(page: page + 1);
  }
}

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
