part of "metron_repository_impl.dart";

mixin _ImprintsRepositoryMixin on _RepositoryState {
  Future<CatalogPage<ImprintList>> getImprintList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.imprintList,
    key: MetronPageCacheKeys.list("imprint_list", page, limit),
    policy: MetronCachePolicies.imprintList,
    fetch: (cancelToken) =>
        _remote.getImprintList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<ImprintList>> searchImprints(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.imprintSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.imprintSearchResults,
    fetch: (cancelToken) =>
        _remote.searchImprints(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<ImprintDetails> getImprintDetails(
    int imprintId, {
    bool forceRefresh = false,
  }) => _details(
    name: "imprint_details",
    id: imprintId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.imprintDetails,
    cache: _local.imprintDetails,
    getRow: _metronEntityDao.getImprint,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: _imprintRowToEntity,
    fetch: _remote.getImprintDetails,
    parse: ImprintDetailsDto.fromJson,
    store: _upsertImprintDetails,
    fromDto: (dto) async =>
        _imprintRowToEntity((await _metronEntityDao.getImprint(imprintId))!),
  );

  Future<void> _upsertImprintDetails(ImprintDetailsDto dto) async {
    if (dto.publisher != null) {
      await _metronEntityDao.upsertPublisher(
        MetronPublishersCompanion(
          id: Value(dto.publisher!.id),
          name: Value(dto.publisher!.name),
          isFullyHydrated: const Value(false),
        ),
      );
    }
    await _metronEntityDao.upsertImprint(
      MetronImprintsCompanion(
        id: Value(dto.id),
        name: Value(dto.name),
        publisherId: Value(dto.publisher?.id),
        imageUrl: Value(dto.image),
        description: Value(dto.desc),
        founded: Value(dto.founded),
        cvId: Value(dto.cvId),
        gcdId: Value(dto.gcdId),
        resourceUrl: Value(dto.resourceUrl),
        modified: Value(dto.modified),
        isFullyHydrated: const Value(true),
      ),
    );
  }

  Future<ImprintDetails> _imprintRowToEntity(MetronImprint row) async {
    ImprintNamedRef? publisher;
    if (row.publisherId != null) {
      final p = await _metronEntityDao.getPublisher(row.publisherId!);
      publisher = ImprintNamedRef(id: row.publisherId!, name: p?.name ?? "");
    }

    return ImprintDetails(
      id: row.id,
      name: row.name,
      publisher: publisher,
      founded: row.founded,
      desc: row.description,
      image: row.imageUrl,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
