part of "metron_repository_impl.dart";

mixin _ReadingListsRepositoryMixin on _RepositoryState {
  Future<CatalogPage<MetronReadingList>> searchReadingLists({
    int page = 1,
    int limit = metronDefaultPageSize,
    String? name,
    String? listType,
    String? attributionSource,
    String? publisher,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.readingList,
    key: MetronPageCacheKeys.readingList(
      page,
      limit,
      name: name,
      listType: listType,
      attributionSource: attributionSource,
      publisher: publisher,
    ),
    policy: MetronCachePolicies.readingList,
    fetch: (cancelToken) => _remote.getReadingLists(
      page: page,
      name: name,
      listType: listType,
      attributionSource: attributionSource,
      publisher: publisher,
      cancelToken: cancelToken,
    ),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<MetronReadingListDetail> getReadingListDetail(
    int id, {
    bool forceRefresh = false,
  }) => _details(
    name: "reading_list_details",
    id: id,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.readingList,
    cache: null,
    getRow: _metronEntityDao.getMetronReadingList,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: (row) => MetronReadingListDetail(
      id: row.id,
      name: row.name,
      slug: row.slug,
      desc: row.description,
      image: row.imageUrl,
      listType: row.listType,
      isPrivate: row.isPrivate ?? false,
      attributionSource: row.attributionSource,
      attributionUrl: row.attributionUrl,
      averageRating: row.averageRating,
      ratingCount: row.ratingCount ?? 0,
      itemsUrl: row.itemsUrl,
      resourceUrl: row.resourceUrl,
      userId: row.userId,
      modified: DateTime.tryParse(row.modified ?? ""),
    ),
    fetch: _remote.getReadingListDetail,
    parse: ReadingListDetailDto.fromJson,
    store: (dto) => _metronEntityDao.upsertMetronReadingList(
      MetronReadingListsCompanion(
        id: Value(dto.id),
        name: Value(dto.name),
        slug: Value(dto.slug),
        userId: Value(dto.userId),
        description: Value(dto.desc),
        imageUrl: Value(dto.image),
        listType: Value(dto.listType),
        isPrivate: Value(dto.isPrivate),
        attributionSource: Value(dto.attributionSource),
        attributionUrl: Value(dto.attributionUrl),
        averageRating: Value(dto.averageRating),
        ratingCount: Value(dto.ratingCount),
        itemsUrl: Value(dto.itemsUrl),
        resourceUrl: Value(dto.resourceUrl),
        modified: Value(dto.modified),
        isFullyHydrated: const Value(true),
      ),
    ),
    fromDto: (dto) => dto.toEntity(),
  );

  Future<List<MetronReadingListItem>> getReadingListItems(
    int id, {
    bool forceRefresh = false,
  }) async {
    final items = <MetronReadingListItem>[];
    for (var page = 1; page <= metronMaxListPages; page++) {
      final response = await _remote.getReadingListItems(id, page: page);
      await _storeReadingListItems(id, response.results, isStart: page == 1);
      items.addAll(response.results.map((item) => item.toEntity()));
      if (response.next == null) break;
    }
    return items;
  }

  /// Fetches the start of a list and stores it, which is enough to show what
  /// the list is about.
  Future<void> fetchReadingListPreview(int id) async {
    final dto = await _remote.getReadingListItems(id);
    await _storeReadingListItems(id, dto.results, isStart: true);
  }

  Future<void> _storeReadingListItems(
    int listId,
    List<ReadingListItemDto> items, {
    required bool isStart,
  }) async {
    // These names come without the format, so they must not replace others.
    await _metronEntityDao.addMissingSeries([
      for (final item in items)
        if ((item.seriesId, item.seriesName) case (final id?, final name?))
          (
            id: id,
            name: name,
            volume: item.seriesVolume,
            yearBegan: item.yearBegan,
          ),
    ]);
    await _metronEntityDao.upsertIssueStubsBatch([
      for (final item in items)
        if (item.issueNumber case final number?)
          MetronIssuesCompanion(
            id: Value(item.issueId),
            number: Value(number),
            seriesId: Value.absentIfNull(item.seriesId),
            storeDate: Value.absentIfNull(_isoDate(item.storeDate)),
            coverDate: Value.absentIfNull(_isoDate(item.coverDate)),
          ),
    ]);
    final entries = [
      for (final item in items)
        MetronReadingListItemsCompanion(
          listId: Value(listId),
          targetId: Value(item.issueId),
          order: Value(item.order),
          issueType: Value(item.issueType),
        ),
    ];
    await (isStart
        ? _junctionDao.replaceMetronReadingListItems(listId, entries)
        : _junctionDao.batchInsertMetronReadingListItems(entries));
  }

  static String? _isoDate(String? date) =>
      DateTime.tryParse(date ?? "")?.toIso8601String();
}
