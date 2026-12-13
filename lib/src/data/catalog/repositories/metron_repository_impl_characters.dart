part of "metron_repository_impl.dart";

mixin _CharactersRepositoryMixin on _RepositoryState {
  Future<CatalogPage<CharacterList>> getCharacterList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.characterList,
    key: MetronPageCacheKeys.list("character_list", page, limit),
    policy: MetronCachePolicies.characterList,
    fetch: (cancelToken) =>
        _remote.getCharacterList(page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CatalogPage<CharacterList>> searchCharacters(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.characterSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) =>
        _remote.searchCharacters(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
  );

  Future<CharacterDetails> getCharacterDetails(
    int characterId, {
    bool forceRefresh = false,
  }) => _details(
    name: "character_details",
    id: characterId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.characterDetails,
    cache: _local.characterDetails,
    getRow: _metronEntityDao.getCharacter,
    isComplete: (row) => row.isFullyHydrated,
    fromRow: (row) => _characterRowToEntity(row.id),
    fetch: _remote.getCharacterDetails,
    parse: CharacterDetailsDto.fromJson,
    store: _upsertCharacterDetails,
    fromDto: (dto) => dto.toEntity(),
  );

  Future<CatalogPage<IssueList>> getCharacterIssueList(
    int characterId, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.characterIssueList,
    key: MetronPageCacheKeys.listOf(
      "character_issue_list",
      characterId,
      page,
      limit,
    ),
    policy: MetronCachePolicies.characterIssueList,
    fetch: (cancelToken) => _remote.getCharacterIssueList(
      characterId,
      page: page,
      cancelToken: cancelToken,
    ),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<void> _upsertCharacterDetails(CharacterDetailsDto dto) async {
    await _metronEntityDao.attachedDatabase.transaction(() async {
      await _metronEntityDao.upsertCharacter(
        MetronCharactersCompanion(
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

      await _junctionDao.clearCharacterJunctions(dto.id);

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
        await _junctionDao.batchInsertCharacterCreators(
          validCreators
              .map(
                (c) => CharacterCreatorsCompanion(
                  characterId: Value(dto.id),
                  creatorId: Value(c.id),
                ),
              )
              .toList(),
        );
      }

      final validTeams = dto.teams.where((t) => t.id > 0).toList();
      for (final team in validTeams) {
        await _metronEntityDao.upsertTeam(
          MetronTeamsCompanion(
            id: Value(team.id),
            name: Value(team.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      if (validTeams.isNotEmpty) {
        await _junctionDao.batchInsertCharacterTeams(
          validTeams
              .map(
                (t) => CharacterTeamsCompanion(
                  characterId: Value(dto.id),
                  teamId: Value(t.id),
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
        await _junctionDao.batchInsertCharacterUniverses(
          validUniverses
              .map(
                (u) => CharacterUniversesCompanion(
                  characterId: Value(dto.id),
                  universeId: Value(u.id),
                ),
              )
              .toList(),
        );
      }
    });
  }

  Future<CharacterDetails> _characterRowToEntity(int characterId) async {
    final row = await _metronEntityDao.getCharacter(characterId);
    if (row == null) {
      throw StateError("Character not found in cache: $characterId");
    }

    final creatorJunctions = await _junctionDao.getCharacterCreators(
      characterId,
    );
    final creators = <CharacterDetailsNamedRef>[];
    for (final j in creatorJunctions) {
      final c = await _metronEntityDao.getCreator(j.creatorId);
      creators.add(
        CharacterDetailsNamedRef(id: j.creatorId, name: c?.name ?? ""),
      );
    }

    final teamJunctions = await _junctionDao.getCharacterTeams(characterId);
    final teams = <CharacterDetailsNamedRef>[];
    for (final j in teamJunctions) {
      final t = await _metronEntityDao.getTeam(j.teamId);
      teams.add(CharacterDetailsNamedRef(id: j.teamId, name: t?.name ?? ""));
    }

    final universeJunctions = await _junctionDao.getCharacterUniverses(
      characterId,
    );
    final universes = <CharacterDetailsNamedRef>[];
    for (final j in universeJunctions) {
      final u = await _metronEntityDao.getUniverse(j.universeId);
      universes.add(
        CharacterDetailsNamedRef(id: j.universeId, name: u?.name ?? ""),
      );
    }

    return CharacterDetails(
      id: row.id,
      name: row.name,
      slug: "",
      alias: row.aliasJson,
      desc: row.description,
      image: row.imageUrl,
      creators: creators,
      teams: teams,
      universes: universes,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}
