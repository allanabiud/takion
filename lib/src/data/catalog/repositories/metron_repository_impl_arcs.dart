part of "metron_repository_impl.dart";

mixin _ArcsRepositoryMixin on _RepositoryState {
  Future<CatalogPage<ArcList>> getArcList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.arcList,
    key: MetronPageCacheKeys.list("arc_list", page, limit),
    policy: MetronCachePolicies.arcList,
    fetch: (cancelToken) =>
        _remote.getArcList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<ArcList>> searchArcs(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.arcSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.arcSearchResults,
    fetch: (cancelToken) =>
        _remote.searchArcs(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<ArcDetails> getArcDetails(int arcId, {bool forceRefresh = false}) =>
      _details(
        name: "arc_details",
        id: arcId,
        forceRefresh: forceRefresh,
        policy: MetronCachePolicies.arcDetails,
        cache: _local.arcDetails,
        getRow: _metronEntityDao.getArc,
        isComplete: (row) => row.isFullyHydrated,
        fromRow: _arcRowToEntity,
        fetch: _remote.getArcDetails,
        parse: ArcDetailsDto.fromJson,
        store: _upsertArcDetails,
        fromDto: (dto) => dto.toEntity(),
      );

  Future<CatalogPage<IssueList>> getArcIssueList(
    int arcId, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.arcIssueList,
    key: MetronPageCacheKeys.listOf("arc_issue_list", arcId, page, limit),
    policy: MetronCachePolicies.arcIssueList,
    fetch: (cancelToken) =>
        _remote.getArcIssueList(arcId, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<List<IssueList>> getArcIssueListAll(
    int arcId, {
    bool forceRefresh = false,
  }) async {
    final issues = <IssueList>[];
    for (var page = 1; page <= metronMaxListPages; page++) {
      final result = await getArcIssueList(
        arcId,
        page: page,
        forceRefresh: forceRefresh,
      );
      issues.addAll(result.results);
      if (!result.hasNext) break;
    }
    return issues;
  }

  Future<void> _upsertArcDetails(ArcDetailsDto dto) async {
    await _metronEntityDao.upsertArc(
      MetronArcsCompanion(
        id: Value(dto.id),
        name: Value(dto.name),
        imageUrl: Value(dto.image),
        description: Value(dto.desc),
        cvId: Value(dto.cvId),
        gcdId: Value(dto.gcdId),
        resourceUrl: Value(dto.resourceUrl),
        modified: Value(dto.modified),
        isFullyHydrated: const Value(true),
      ),
    );
  }

  ArcDetails _arcRowToEntity(MetronArc row) {
    return ArcDetails(
      id: row.id,
      name: row.name,
      desc: row.description,
      image: row.imageUrl,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
