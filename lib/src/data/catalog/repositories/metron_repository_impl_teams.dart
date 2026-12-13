part of "metron_repository_impl.dart";

mixin _TeamsRepositoryMixin on _RepositoryState {
  Future<CatalogPage<TeamList>> getTeamList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.teamList,
    key: MetronPageCacheKeys.list("team_list", page, limit),
    policy: MetronCachePolicies.teamList,
    fetch: (cancelToken) =>
        _remote.getTeamList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<TeamList>> searchTeams(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.teamSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.teamSearchResults,
    fetch: (cancelToken) =>
        _remote.searchTeams(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<TeamDetails> getTeamDetails(int teamId, {bool forceRefresh = false}) =>
      _details(
        name: "team_details",
        id: teamId,
        forceRefresh: forceRefresh,
        policy: MetronCachePolicies.teamDetails,
        cache: _local.teamDetails,
        getRow: _metronEntityDao.getTeam,
        isComplete: (row) => row.isFullyHydrated,
        fromRow: (row) => _teamRowToEntity(row.id),
        fetch: _remote.getTeamDetails,
        parse: TeamDetailsDto.fromJson,
        store: _upsertTeamDetails,
        fromDto: (dto) => dto.toEntity(),
      );

  Future<CatalogPage<IssueList>> getTeamIssueList(
    int teamId, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.teamIssueList,
    key: MetronPageCacheKeys.listOf("team_issue_list", teamId, page, limit),
    policy: MetronCachePolicies.teamIssueList,
    fetch: (cancelToken) =>
        _remote.getTeamIssueList(teamId, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<void> _upsertTeamDetails(TeamDetailsDto dto) async {
    await _metronEntityDao.attachedDatabase.transaction(() async {
      await _metronEntityDao.upsertTeam(
        MetronTeamsCompanion(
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

      await _junctionDao.clearTeamJunctions(dto.id);

      final validCreators = dto.creators.where((c) => c.id > 0).toList();
      for (final creator in validCreators) {
        await _metronEntityDao.upsertCreator(
          MetronCreatorsCompanion(
            id: Value(creator.id),
            name: Value(creator.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      if (validCreators.isNotEmpty) {
        await _junctionDao.batchInsertCreatorTeams(
          validCreators
              .map(
                (c) => CreatorTeamsCompanion(
                  creatorId: Value(c.id),
                  teamId: Value(dto.id),
                ),
              )
              .toList(),
        );
      }

      final validUniverses = dto.universes.where((u) => u.id > 0).toList();
      for (final universe in validUniverses) {
        await _metronEntityDao.upsertUniverse(
          MetronUniversesCompanion(
            id: Value(universe.id),
            name: Value(universe.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      if (validUniverses.isNotEmpty) {
        await _junctionDao.batchInsertTeamUniverses(
          validUniverses
              .map(
                (u) => TeamUniversesCompanion(
                  teamId: Value(dto.id),
                  universeId: Value(u.id),
                ),
              )
              .toList(),
        );
      }
    });
  }

  Future<TeamDetails> _teamRowToEntity(int teamId) async {
    final row = await _metronEntityDao.getTeam(teamId);
    if (row == null) {
      throw StateError("Team not found in cache: $teamId");
    }

    final creatorJunctions = await _junctionDao.getTeamCreators(teamId);
    final creators = <TeamCreatorRef>[];
    for (final j in creatorJunctions) {
      final c = await _metronEntityDao.getCreator(j.creatorId);
      creators.add(TeamCreatorRef(id: j.creatorId, name: c?.name ?? ""));
    }

    final universeJunctions = await _junctionDao.getTeamUniverses(teamId);
    final universes = <UniverseNamedRef>[];
    for (final j in universeJunctions) {
      final u = await _metronEntityDao.getUniverse(j.universeId);
      universes.add(UniverseNamedRef(id: j.universeId, name: u?.name ?? ""));
    }

    return TeamDetails(
      id: row.id,
      name: row.name,
      desc: row.description,
      image: row.imageUrl,
      creators: creators,
      universes: universes,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
