part of "metron_repository_impl.dart";

mixin _UniversesRepositoryMixin on _RepositoryState {
  Future<CatalogPage<UniverseList>> getUniverseList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.universeList,
    key: MetronPageCacheKeys.list("universe_list", page, limit),
    policy: MetronCachePolicies.universeList,
    fetch: (cancelToken) =>
        _remote.getUniverseList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<UniverseList>> searchUniverses(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.universeSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.universeSearchResults,
    fetch: (cancelToken) =>
        _remote.searchUniverses(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<UniverseDetails> getUniverseDetails(
    int universeId, {
    bool forceRefresh = false,
  }) => _details(
    name: "universe_details",
    id: universeId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.universeDetails,
    cache: _local.universeDetails,
    getRow: _metronEntityDao.getUniverse,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: _universeRowToEntity,
    fetch: _remote.getUniverseDetails,
    parse: UniverseDetailsDto.fromJson,
    store: _upsertUniverseDetails,
    fromDto: (dto) => dto.toEntity(),
  );

  Future<void> _upsertUniverseDetails(UniverseDetailsDto dto) async {
    await _metronEntityDao.attachedDatabase.transaction(() async {
      if (dto.publisher != null && dto.publisher!.id > 0) {
        await _metronEntityDao.upsertPublisher(
          MetronPublishersCompanion(
            id: Value(dto.publisher!.id),
            name: Value(dto.publisher!.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      await _metronEntityDao.upsertUniverse(
        MetronUniversesCompanion(
          id: Value(dto.id),
          name: Value(dto.name),
          designation: Value(dto.designation),
          publisherId: Value(dto.publisher?.id),
          imageUrl: Value(dto.image),
          description: Value(dto.desc),
          gcdId: Value(dto.gcdId),
          resourceUrl: Value(dto.resourceUrl),
          modified: Value(dto.modified),
          isFullyHydrated: const Value(true),
        ),
      );
    });
  }

  Future<UniverseDetails> _universeRowToEntity(MetronUniverse row) async {
    UniverseNamedRef? publisher;
    if (row.publisherId != null) {
      final p = await _metronEntityDao.getPublisher(row.publisherId!);
      publisher = UniverseNamedRef(id: row.publisherId!, name: p?.name ?? "");
    }

    return UniverseDetails(
      id: row.id,
      name: row.name,
      publisher: publisher,
      designation: row.designation,
      desc: row.description,
      gcdId: row.gcdId,
      image: row.imageUrl,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
