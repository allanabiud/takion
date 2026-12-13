part of "metron_repository_impl.dart";

mixin _PublishersRepositoryMixin on _RepositoryState {
  Future<CatalogPage<PublisherList>> getPublisherList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.publisherList,
    key: MetronPageCacheKeys.list("publisher_list", page, limit),
    policy: MetronCachePolicies.publisherList,
    fetch: (cancelToken) =>
        _remote.getPublisherList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<PublisherList>> searchPublishers(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.publisherSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.publisherSearchResults,
    fetch: (cancelToken) =>
        _remote.searchPublishers(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<PublisherDetails> getPublisherDetails(
    int publisherId, {
    bool forceRefresh = false,
  }) => _details(
    name: "publisher_details",
    id: publisherId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.publisherDetails,
    cache: _local.publisherDetails,
    getRow: _metronEntityDao.getPublisher,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: _publisherRowToEntity,
    fetch: _remote.getPublisherDetails,
    parse: PublisherDetailsDto.fromJson,
    store: _upsertPublisherDetails,
    fromDto: (dto) async => _publisherRowToEntity(
      (await _metronEntityDao.getPublisher(publisherId))!,
    ),
  );

  Future<CatalogPage<SeriesList>> getPublisherSeriesList(
    int publisherId, {
    int page = 1,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.publisherSeriesList,
    key: MetronPageCacheKeys.listOf(
      "publisher_series_list",
      publisherId,
      page,
      metronDefaultPageSize,
    ),
    policy: MetronCachePolicies.publisherSeriesList,
    fetch: (cancelToken) => _remote.getPublisherSeriesList(
      publisherId,
      page: page,
      cancelToken: cancelToken,
    ),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onSeriesFetched,
  );

  Future<void> _upsertPublisherDetails(PublisherDetailsDto dto) async {
    await _metronEntityDao.upsertPublisher(
      MetronPublishersCompanion(
        id: Value(dto.id),
        name: Value(dto.name),
        imageUrl: Value(dto.image),
        description: Value(dto.desc),
        country: Value(dto.country),
        founded: Value(dto.founded),
        cvId: Value(dto.cvId),
        gcdId: Value(dto.gcdId),
        resourceUrl: Value(dto.resourceUrl),
        modified: Value(dto.modified),
        isFullyHydrated: const Value(true),
      ),
    );
  }

  PublisherDetails _publisherRowToEntity(MetronPublisher row) {
    return PublisherDetails(
      id: row.id,
      name: row.name,
      founded: row.founded,
      country: row.country,
      desc: row.description,
      image: row.imageUrl,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
