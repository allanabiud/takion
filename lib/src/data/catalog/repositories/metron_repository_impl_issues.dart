part of "metron_repository_impl.dart";

mixin _IssuesRepositoryMixin on _RepositoryState {
  final _issueDetailsGate = _AsyncConcurrencyGate(4);

  Future<IssueDetails> getIssueDetails(
    int issueId, {
    bool forceRefresh = false,
  }) => _details(
    name: "issue_details",
    id: issueId,
    forceRefresh: forceRefresh,
    policy: MetronCachePolicies.issueDetails,
    cache: _local.issueDetails,
    getRow: _metronEntityDao.getIssue,
    // Every issue has a series, so one without has lost it. Fetch it again.
    isComplete: (row) => row.isFullyHydrated && row.seriesId != null,
    fromRow: _issueRowToEntity,
    fetch: (id) async {
      await _issueDetailsGate.acquire();
      try {
        return await _remote.getIssueDetails(id);
      } finally {
        _issueDetailsGate.release();
      }
    },
    parse: IssueDetailsDto.fromJson,
    store: (dto) async {
      await _upsertIssueDetails(dto);
      _indexSeriesNames([dto.series?.name]);
    },
    fromDto: (dto) => dto.toEntity(),
  );

  Future<CatalogPage<IssueList>> searchIssues(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.issueSearch,
    key: MetronPageCacheKeys.search(query, page, limit),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) =>
        _remote.searchIssues(query, page: page, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    page: page,
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<CatalogPage<IssueList>> searchIssuesByUpc(
    String upc, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.issueSearch,
    key: MetronPageCacheKeys.search("upc:$upc", 1, 1),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) =>
        _remote.searchIssuesByUpc(upc, cancelToken: cancelToken),
    toEntity: (dto) => dto.toEntity(),
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<CatalogPage<IssueList>> searchIssuesByUpcPrefix(
    String prefix, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) => _page(
    cache: _local.issueSearch,
    key: MetronPageCacheKeys.search("upc_prefix:$prefix", 1, 1),
    policy: MetronCachePolicies.searchResults,
    fetch: (cancelToken) => _allPages(
      (page) => _remote.searchIssuesByUpcPrefix(
        prefix,
        page: page,
        cancelToken: cancelToken,
      ),
      maxPages: metronMaxWalkPages,
    ),
    toEntity: (dto) => dto.toEntity(),
    cancelToken: cancelToken,
    forceRefresh: forceRefresh,
    onFetched: _onIssuesFetched,
  );

  Future<void> _upsertIssueDetails(IssueDetailsDto dto) async {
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
      if (dto.imprint != null && dto.imprint!.id > 0) {
        await _metronEntityDao.upsertImprint(
          MetronImprintsCompanion(
            id: Value(dto.imprint!.id),
            name: Value(dto.imprint!.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }
      if (dto.series != null && dto.series!.id > 0) {
        await _metronEntityDao.upsertSeries(
          MetronSeriesCompanion(
            id: Value(dto.series!.id),
            name: Value(dto.series!.title),
            sortName: Value(dto.series!.sortName),
            volume: Value(dto.series!.volume),
            yearBegan: Value(dto.series!.yearBegan),
            seriesTypeId: Value(dto.series!.seriesType?.id),
            seriesTypeName: Value(dto.series!.seriesType?.name),
            isFullyHydrated: const Value(false),
          ),
        );
      }

      await _metronEntityDao.upsertIssue(
        MetronIssuesCompanion(
          id: Value(dto.id),
          number: Value(dto.number),
          seriesId: Value(dto.series?.id),
          coverDate: Value(dto.coverDate),
          storeDate: Value(dto.storeDate),
          focDate: Value(dto.focDate),
          imageUrl: Value(dto.image),
          description: Value(dto.description),
          pageCount: Value(dto.page),
          price: Value(dto.price),
          sku: Value(dto.sku),
          upc: Value(dto.upc),
          isbn: Value(dto.isbn),
          coverHash: Value(dto.coverHash),
          publisherId: Value(dto.publisher?.id),
          imprintId: Value(dto.imprint?.id),
          cvId: Value(dto.cvId),
          gcdId: Value(dto.gcdId),
          resourceUrl: Value(dto.resourceUrl),
          modified: Value(dto.modified),
          variantsJson: Value(
            dto.variants.isNotEmpty
                ? jsonEncode(dto.variants.map((v) => v.toJson()).toList())
                : null,
          ),
          reprintsJson: Value(
            dto.reprints.isNotEmpty
                ? jsonEncode(dto.reprints.map((r) => r.toJson()).toList())
                : null,
          ),
          isFullyHydrated: const Value(true),
        ),
      );

      await _junctionDao.clearIssueJunctions(dto.id);

      final validCharacters = dto.characters.where((c) => c.id > 0).toList();
      if (validCharacters.isNotEmpty) {
        await _metronEntityDao.upsertCharacterStubsBatch(
          validCharacters
              .map(
                (c) => MetronCharactersCompanion(
                  id: Value(c.id),
                  name: Value(c.name),
                  isFullyHydrated: const Value(false),
                ),
              )
              .toList(),
        );
        await _junctionDao.batchInsertIssueCharacters(
          validCharacters
              .asMap()
              .entries
              .map(
                (e) => IssueCharactersCompanion(
                  issueId: Value(dto.id),
                  characterId: Value(e.value.id),
                  sortOrder: Value(e.key),
                ),
              )
              .toList(),
        );
      }

      final validCreators = dto.credits
          .map((credit) {
            final creatorId =
                (credit.creatorId != null && credit.creatorId! > 0)
                ? credit.creatorId!
                : credit.id;
            return (credit: credit, creatorId: creatorId);
          })
          .where((entry) => entry.creatorId > 0)
          .toList();

      if (validCreators.isNotEmpty) {
        await _metronEntityDao.upsertCreatorStubsBatch(
          validCreators
              .map(
                (entry) => MetronCreatorsCompanion(
                  id: Value(entry.creatorId),
                  name: Value(entry.credit.creator ?? ""),
                  isFullyHydrated: const Value(false),
                ),
              )
              .toList(),
        );
        await _junctionDao.batchInsertIssueCreators(
          validCreators.asMap().entries.map((e) {
            final entry = e.value;
            return IssueCreatorsCompanion(
              issueId: Value(dto.id),
              creatorId: Value(entry.creatorId),
              role: Value(
                entry.credit.roles.isNotEmpty
                    ? entry.credit.roles.map((r) => r.name).join(", ")
                    : null,
              ),
              sortOrder: Value(e.key),
            );
          }).toList(),
        );
      }

      final validArcs = dto.arcs.where((a) => a.id > 0).toList();
      if (validArcs.isNotEmpty) {
        await _metronEntityDao.upsertArcStubsBatch(
          validArcs
              .map(
                (a) => MetronArcsCompanion(
                  id: Value(a.id),
                  name: Value(a.name),
                  isFullyHydrated: const Value(false),
                ),
              )
              .toList(),
        );
        await _junctionDao.batchInsertIssueArcs(
          validArcs
              .asMap()
              .entries
              .map(
                (e) => IssueArcsCompanion(
                  issueId: Value(dto.id),
                  arcId: Value(e.value.id),
                  sortOrder: Value(e.key),
                ),
              )
              .toList(),
        );
      }

      final validTeams = dto.teams.where((t) => t.id > 0).toList();
      if (validTeams.isNotEmpty) {
        await _metronEntityDao.upsertTeamStubsBatch(
          validTeams
              .map(
                (t) => MetronTeamsCompanion(
                  id: Value(t.id),
                  name: Value(t.name),
                  isFullyHydrated: const Value(false),
                ),
              )
              .toList(),
        );
        await _junctionDao.batchInsertIssueTeams(
          validTeams
              .asMap()
              .entries
              .map(
                (e) => IssueTeamsCompanion(
                  issueId: Value(dto.id),
                  teamId: Value(e.value.id),
                  sortOrder: Value(e.key),
                ),
              )
              .toList(),
        );
      }

      final validUniverses = dto.universes.where((u) => u.id > 0).toList();
      if (validUniverses.isNotEmpty) {
        await _metronEntityDao.upsertUniverseStubsBatch(
          validUniverses
              .map(
                (u) => MetronUniversesCompanion(
                  id: Value(u.id),
                  name: Value(u.name),
                  isFullyHydrated: const Value(false),
                ),
              )
              .toList(),
        );
        await _junctionDao.batchInsertIssueUniverses(
          validUniverses
              .asMap()
              .entries
              .map(
                (e) => IssueUniversesCompanion(
                  issueId: Value(dto.id),
                  universeId: Value(e.value.id),
                  sortOrder: Value(e.key),
                ),
              )
              .toList(),
        );
      }
    });
    await _addSubscribedToPullList([
      (
        issueId: dto.id,
        seriesId: dto.series?.id,
        date: dto.storeDate ?? dto.coverDate,
      ),
    ]);
  }

  Future<IssueDetails> _issueRowToEntity(MetronIssue row) async {
    IssueDetailsSeries? series;
    if (row.seriesId != null) {
      final s = await _metronEntityDao.getSeries(row.seriesId!);
      if (s != null) {
        series = IssueDetailsSeries(
          id: s.id,
          name: s.name,
          sortName: s.sortName,
          volume: s.volume,
          yearBegan: s.yearBegan,
          seriesType: s.seriesTypeName != null
              ? IssueDetailsNamedRef(
                  id: s.seriesTypeId ?? 0,
                  name: s.seriesTypeName!,
                )
              : null,
        );
      }
    }

    IssueDetailsNamedRef? publisher;
    if (row.publisherId != null) {
      final p = await _metronEntityDao.getPublisher(row.publisherId!);
      if (p != null) {
        publisher = IssueDetailsNamedRef(id: p.id, name: p.name);
      }
    }

    IssueDetailsNamedRef? imprint;
    if (row.imprintId != null) {
      final i = await _metronEntityDao.getImprint(row.imprintId!);
      if (i != null) {
        imprint = IssueDetailsNamedRef(id: i.id, name: i.name);
      }
    }

    final characterJunctions = await _junctionDao.getIssueCharacters(row.id);
    final characterIds = characterJunctions.map((j) => j.characterId).toList();
    final characterMap = await _metronEntityDao.getCharactersByIds(
      characterIds,
    );
    final characters = characterJunctions
        .map(
          (j) => IssueDetailsParticipation(
            id: j.characterId,
            name: characterMap[j.characterId]?.name ?? "",
          ),
        )
        .toList();

    final arcJunctions = await _junctionDao.getIssueArcs(row.id);
    final arcIds = arcJunctions.map((j) => j.arcId).toList();
    final arcMap = await _metronEntityDao.getArcsByIds(arcIds);
    final arcs = arcJunctions
        .map(
          (j) => IssueDetailsParticipation(
            id: j.arcId,
            name: arcMap[j.arcId]?.name ?? "",
          ),
        )
        .toList();

    final teamJunctions = await _junctionDao.getIssueTeams(row.id);
    final teamIds = teamJunctions.map((j) => j.teamId).toList();
    final teamMap = await _metronEntityDao.getTeamsByIds(teamIds);
    final teams = teamJunctions
        .map(
          (j) => IssueDetailsParticipation(
            id: j.teamId,
            name: teamMap[j.teamId]?.name ?? "",
          ),
        )
        .toList();

    final universeJunctions = await _junctionDao.getIssueUniverses(row.id);
    final universeIds = universeJunctions.map((j) => j.universeId).toList();
    final universeMap = await _metronEntityDao.getUniversesByIds(universeIds);
    final universes = universeJunctions
        .map(
          (j) => IssueDetailsParticipation(
            id: j.universeId,
            name: universeMap[j.universeId]?.name ?? "",
          ),
        )
        .toList();

    final creditJunctions = await _junctionDao.getIssueCreators(row.id);
    final creatorIds = creditJunctions.map((j) => j.creatorId).toList();
    final creatorMap = await _metronEntityDao.getCreatorsByIds(creatorIds);
    final credits = creditJunctions
        .map(
          (j) => IssueDetailsCredit(
            id: j.creatorId,
            creator: creatorMap[j.creatorId]?.name,
            creatorId: j.creatorId,
            roles: j.role != null
                ? j.role!
                      .split(", ")
                      .map((r) => IssueDetailsCreditRole(id: 0, name: r))
                      .toList()
                : const [],
          ),
        )
        .toList();

    return IssueDetails(
      id: row.id,
      number: row.number,
      series: series,
      publisher: publisher,
      imprint: imprint,
      coverDate: row.coverDate != null
          ? DateTime.tryParse(row.coverDate!)
          : null,
      storeDate: row.storeDate != null
          ? DateTime.tryParse(row.storeDate!)
          : null,
      focDate: row.focDate != null ? DateTime.tryParse(row.focDate!) : null,
      image: row.imageUrl,
      description: row.description,
      page: row.pageCount,
      price: row.price,
      sku: row.sku,
      upc: row.upc,
      isbn: row.isbn,
      coverHash: row.coverHash,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
      characters: characters,
      arcs: arcs,
      teams: teams,
      universes: universes,
      reprints: row.reprintsJson != null
          ? (jsonDecode(row.reprintsJson!) as List)
                .map(
                  (r) => IssueDetailsReprintDto.fromJson(
                    r as Map<String, dynamic>,
                  ).toEntity(),
                )
                .toList()
          : [],
      variants: row.variantsJson != null
          ? (jsonDecode(row.variantsJson!) as List)
                .map(
                  (v) => IssueDetailsVariantDto.fromJson(
                    v as Map<String, dynamic>,
                  ).toEntity(),
                )
                .toList()
          : [],
      credits: credits,
    );
  }
}
