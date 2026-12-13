import "package:takion/src/data/common/drift/daos/junction_dao.dart";
import "package:takion/src/data/common/drift/daos/metron_entity_dao.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/entities.dart";

class EntityMapper {
  final MetronEntityDao _entityDao;
  final JunctionDao _junctionDao;

  EntityMapper(this._entityDao, this._junctionDao);

  Future<IssueDetails> issueToEntity(MetronIssue row) async {
    final lookups = await _buildLookups([row]);
    return _issueToEntity(row, lookups);
  }

  Future<List<IssueDetails>> batchIssueToEntity(List<MetronIssue> rows) async {
    if (rows.isEmpty) return <IssueDetails>[];
    final lookups = await _buildLookups(rows);
    return rows.map((row) => _issueToEntity(row, lookups)).toList();
  }

  Future<_IssueLookups> _buildLookups(List<MetronIssue> rows) async {
    final issueIds = rows.map((r) => r.id).toList();
    final seriesIds = <int>{};
    final publisherIds = <int>{};
    final imprintIds = <int>{};
    for (final row in rows) {
      if (row.seriesId != null) seriesIds.add(row.seriesId!);
      if (row.publisherId != null) publisherIds.add(row.publisherId!);
      if (row.imprintId != null) imprintIds.add(row.imprintId!);
    }

    final charactersByIssue = await _junctionDao.getIssueCharactersForIssues(
      issueIds,
    );
    final arcsByIssue = await _junctionDao.getIssueArcsForIssues(issueIds);
    final teamsByIssue = await _junctionDao.getIssueTeamsForIssues(issueIds);
    final universesByIssue = await _junctionDao.getIssueUniversesForIssues(
      issueIds,
    );
    final creatorsByIssue = await _junctionDao.getIssueCreatorsForIssues(
      issueIds,
    );

    final characterIds = <int>{};
    final arcIds = <int>{};
    final teamIds = <int>{};
    final universeIds = <int>{};
    final creatorIds = <int>{};
    for (final list in charactersByIssue.values) {
      for (final j in list) {
        characterIds.add(j.characterId);
      }
    }
    for (final list in arcsByIssue.values) {
      for (final j in list) {
        arcIds.add(j.arcId);
      }
    }
    for (final list in teamsByIssue.values) {
      for (final j in list) {
        teamIds.add(j.teamId);
      }
    }
    for (final list in universesByIssue.values) {
      for (final j in list) {
        universeIds.add(j.universeId);
      }
    }
    for (final list in creatorsByIssue.values) {
      for (final j in list) {
        creatorIds.add(j.creatorId);
      }
    }

    final seriesById = await _entityDao.getSeriesByIds(seriesIds.toList());
    final publisherById = await _entityDao.getPublishersByIds(
      publisherIds.toList(),
    );
    final imprintById = await _entityDao.getImprintsByIds(imprintIds.toList());
    final characterById = await _entityDao.getCharactersByIds(
      characterIds.toList(),
    );
    final arcById = await _entityDao.getArcsByIds(arcIds.toList());
    final teamById = await _entityDao.getTeamsByIds(teamIds.toList());
    final universeById = await _entityDao.getUniversesByIds(
      universeIds.toList(),
    );
    final creatorById = await _entityDao.getCreatorsByIds(creatorIds.toList());

    return _IssueLookups(
      seriesById: seriesById,
      publisherById: publisherById,
      imprintById: imprintById,
      characterById: characterById,
      arcById: arcById,
      teamById: teamById,
      universeById: universeById,
      creatorById: creatorById,
      charactersByIssue: charactersByIssue,
      arcsByIssue: arcsByIssue,
      teamsByIssue: teamsByIssue,
      universesByIssue: universesByIssue,
      creatorsByIssue: creatorsByIssue,
    );
  }

  IssueDetails _issueToEntity(MetronIssue row, _IssueLookups lookups) {
    IssueDetailsSeries? series;
    if (row.seriesId != null) {
      final s = lookups.seriesById[row.seriesId];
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
      final p = lookups.publisherById[row.publisherId];
      if (p != null) {
        publisher = IssueDetailsNamedRef(id: p.id, name: p.name);
      }
    }

    IssueDetailsNamedRef? imprint;
    if (row.imprintId != null) {
      final i = lookups.imprintById[row.imprintId];
      if (i != null) {
        imprint = IssueDetailsNamedRef(id: i.id, name: i.name);
      }
    }

    final characterJunctions = lookups.charactersByIssue[row.id] ?? const [];
    final characters = <IssueDetailsParticipation>[
      for (final j in characterJunctions)
        IssueDetailsParticipation(
          id: j.characterId,
          name: lookups.characterById[j.characterId]?.name ?? "",
        ),
    ];

    final arcJunctions = lookups.arcsByIssue[row.id] ?? const [];
    final arcs = <IssueDetailsParticipation>[
      for (final j in arcJunctions)
        IssueDetailsParticipation(
          id: j.arcId,
          name: lookups.arcById[j.arcId]?.name ?? "",
        ),
    ];

    final teamJunctions = lookups.teamsByIssue[row.id] ?? const [];
    final teams = <IssueDetailsParticipation>[
      for (final j in teamJunctions)
        IssueDetailsParticipation(
          id: j.teamId,
          name: lookups.teamById[j.teamId]?.name ?? "",
        ),
    ];

    final universeJunctions = lookups.universesByIssue[row.id] ?? const [];
    final universes = <IssueDetailsParticipation>[
      for (final j in universeJunctions)
        IssueDetailsParticipation(
          id: j.universeId,
          name: lookups.universeById[j.universeId]?.name ?? "",
        ),
    ];

    final creditJunctions = lookups.creatorsByIssue[row.id] ?? const [];
    final credits = <IssueDetailsCredit>[
      for (final j in creditJunctions)
        IssueDetailsCredit(
          id: j.creatorId,
          creator: lookups.creatorById[j.creatorId]?.name,
          creatorId: j.creatorId,
          roles: j.role != null
              ? j.role!
                    .split(", ")
                    .map((r) => IssueDetailsCreditRole(id: 0, name: r))
                    .toList()
              : const [],
        ),
    ];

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
      credits: credits,
    );
  }

  Future<SeriesDetails> seriesToEntity(MetronSery row) async {
    SeriesDetailsNamedRef? publisher;
    if (row.publisherId != null) {
      final p = await _entityDao.getPublisher(row.publisherId!);
      if (p != null) {
        publisher = SeriesDetailsNamedRef(id: p.id, name: p.name);
      }
    }

    return SeriesDetails(
      id: row.id,
      name: row.name,
      sortName: row.sortName,
      volume: row.volume,
      seriesType: row.seriesTypeName != null
          ? SeriesDetailsNamedRef(
              id: row.seriesTypeId ?? 0,
              name: row.seriesTypeName!,
            )
          : null,
      status: row.status,
      yearBegan: row.yearBegan,
      yearEnd: row.yearEnd,
      description: row.description,
      issueCount: row.issueCount,
      image: row.computedCoverUrl,
      publisher: publisher,
      cvId: row.cvId,
      gcdId: row.gcdId,
      resourceUrl: row.resourceUrl,
      modified: row.modified != null ? DateTime.tryParse(row.modified!) : null,
    );
  }
}

class _IssueLookups {
  _IssueLookups({
    required this.seriesById,
    required this.publisherById,
    required this.imprintById,
    required this.characterById,
    required this.arcById,
    required this.teamById,
    required this.universeById,
    required this.creatorById,
    required this.charactersByIssue,
    required this.arcsByIssue,
    required this.teamsByIssue,
    required this.universesByIssue,
    required this.creatorsByIssue,
  });

  final Map<int, MetronSery> seriesById;
  final Map<int, MetronPublisher> publisherById;
  final Map<int, MetronImprint> imprintById;
  final Map<int, MetronCharacter> characterById;
  final Map<int, MetronArc> arcById;
  final Map<int, MetronTeam> teamById;
  final Map<int, MetronUniverse> universeById;
  final Map<int, MetronCreator> creatorById;
  final Map<int, List<IssueCharacter>> charactersByIssue;
  final Map<int, List<IssueArc>> arcsByIssue;
  final Map<int, List<IssueTeam>> teamsByIssue;
  final Map<int, List<IssueUniverse>> universesByIssue;
  final Map<int, List<IssueCreator>> creatorsByIssue;
}
