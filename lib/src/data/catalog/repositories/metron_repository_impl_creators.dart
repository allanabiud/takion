part of "metron_repository_impl.dart";

mixin _CreatorsRepositoryMixin on _RepositoryState {
  Future<CatalogPage<CreatorList>> getCreatorList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.creatorList,
    key: MetronPageCacheKeys.list("creator_list", page, limit),
    policy: MetronCachePolicies.creatorList,
    fetch: (cancelToken) =>
        _remote.getCreatorList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<CreatorList>> searchCreators(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.creatorSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.creatorSearchResults,
    fetch: (cancelToken) =>
        _remote.searchCreators(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CreatorDetails> getCreatorDetails(
    int creatorId, {
    bool forceRefresh = false,
  }) => _details(
    name: "creator_details",
    id: creatorId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.creatorDetails,
    cache: _local.creatorDetails,
    getRow: _metronEntityDao.getCreator,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: _creatorRowToEntity,
    fetch: _remote.getCreatorDetails,
    parse: CreatorDetailsDto.fromJson,
    store: _upsertCreatorDetails,
    fromDto: (dto) => dto.toEntity(),
  );

  Future<void> _upsertCreatorDetails(CreatorDetailsDto dto) async {
    await _metronEntityDao.attachedDatabase.transaction(() async {
      await _metronEntityDao.upsertCreator(
        MetronCreatorsCompanion(
          id: Value(dto.id),
          name: Value(dto.name),
          imageUrl: Value(dto.image),
          description: Value(dto.desc),
          birth: Value(dto.birth),
          death: Value(dto.death),
          aliasJson: Value(dto.alias.isNotEmpty ? jsonEncode(dto.alias) : null),
          cvId: Value(dto.cvId),
          gcdId: Value(dto.gcdId),
          resourceUrl: Value(dto.resourceUrl),
          modified: Value(dto.modified),
          isFullyHydrated: const Value(true),
        ),
      );
    });
  }

  CreatorDetails _creatorRowToEntity(MetronCreator row) {
    return CreatorDetails(
      id: row.id,
      name: row.name,
      birth: row.birth != null ? DateTime.tryParse(row.birth!) : null,
      death: row.death != null ? DateTime.tryParse(row.death!) : null,
      desc: row.description,
      image: row.imageUrl,
      alias: row.aliasJson != null
          ? (jsonDecode(row.aliasJson!) as List<dynamic>).cast<String>()
          : const [],
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
