import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class JunctionDao extends DatabaseAccessor<AppDatabase> {
  JunctionDao(super.db);

  Future<void> batchInsertIssueCreators(
    List<IssueCreatorsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.issueCreators, entries);
    });
  }

  Future<void> batchInsertIssueCharacters(
    List<IssueCharactersCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.issueCharacters, entries);
    });
  }

  Future<void> batchInsertIssueArcs(List<IssueArcsCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.issueArcs, entries);
    });
  }

  Future<void> batchInsertIssueTeams(List<IssueTeamsCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.issueTeams, entries);
    });
  }

  Future<void> batchInsertIssueUniverses(
    List<IssueUniversesCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.issueUniverses, entries);
    });
  }

  Future<void> insertIgnoreAssociatedSeries(
    AssociatedSeriesCompanion entry,
  ) async {
    await into(attachedDatabase.associatedSeries).insertOnConflictUpdate(entry);
  }

  Future<void> batchInsertCharacterCreators(
    List<CharacterCreatorsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.characterCreators, entries);
    });
  }

  Future<void> batchInsertCharacterTeams(
    List<CharacterTeamsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.characterTeams, entries);
    });
  }

  Future<void> batchInsertCharacterUniverses(
    List<CharacterUniversesCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.characterUniverses, entries);
    });
  }

  Future<void> batchInsertCreatorTeams(
    List<CreatorTeamsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.creatorTeams, entries);
    });
  }

  Future<void> batchInsertTeamUniverses(
    List<TeamUniversesCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.teamUniverses, entries);
    });
  }

  Future<void> batchInsertMetronReadingListItems(
    List<MetronReadingListItemsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(
        attachedDatabase.metronReadingListItems,
        entries,
      );
    });
  }

  /// Puts the start of a list in place of everything stored of it.
  Future<void> replaceMetronReadingListItems(
    int listId,
    List<MetronReadingListItemsCompanion> entries,
  ) => transaction(() async {
    await clearMetronReadingListItems(listId);
    await batchInsertMetronReadingListItems(entries);
  });

  Future<void> clearMetronReadingListItems(int listId) async {
    await (delete(
      attachedDatabase.metronReadingListItems,
    )..where((t) => t.listId.equals(listId))).go();
  }

  Future<List<IssueCharacter>> getIssueCharacters(int issueId) async {
    return (select(attachedDatabase.issueCharacters)
          ..where((t) => t.issueId.equals(issueId))
          ..orderBy([
            (u) =>
                OrderingTerm(expression: u.sortOrder, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Map<int, List<IssueCharacter>>> getIssueCharactersForIssues(
    List<int> issueIds,
  ) async {
    if (issueIds.isEmpty) return {};
    final rows =
        await (select(attachedDatabase.issueCharacters)
              ..where((t) => t.issueId.isIn(issueIds))
              ..orderBy([
                (u) => OrderingTerm(
                  expression: u.sortOrder,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();
    return _groupByIssue(rows, (row) => row.issueId);
  }

  Future<List<IssueCreator>> getIssueCreators(int issueId) async {
    return (select(attachedDatabase.issueCreators)
          ..where((t) => t.issueId.equals(issueId))
          ..orderBy([
            (u) =>
                OrderingTerm(expression: u.sortOrder, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Map<int, List<IssueCreator>>> getIssueCreatorsForIssues(
    List<int> issueIds,
  ) async {
    if (issueIds.isEmpty) return {};
    final rows =
        await (select(attachedDatabase.issueCreators)
              ..where((t) => t.issueId.isIn(issueIds))
              ..orderBy([
                (u) => OrderingTerm(
                  expression: u.sortOrder,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();
    return _groupByIssue(rows, (row) => row.issueId);
  }

  Future<List<IssueArc>> getIssueArcs(int issueId) async {
    return (select(attachedDatabase.issueArcs)
          ..where((t) => t.issueId.equals(issueId))
          ..orderBy([
            (u) =>
                OrderingTerm(expression: u.sortOrder, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Map<int, List<IssueArc>>> getIssueArcsForIssues(
    List<int> issueIds,
  ) async {
    if (issueIds.isEmpty) return {};
    final rows =
        await (select(attachedDatabase.issueArcs)
              ..where((t) => t.issueId.isIn(issueIds))
              ..orderBy([
                (u) => OrderingTerm(
                  expression: u.sortOrder,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();
    return _groupByIssue(rows, (row) => row.issueId);
  }

  Future<List<IssueTeam>> getIssueTeams(int issueId) async {
    return (select(attachedDatabase.issueTeams)
          ..where((t) => t.issueId.equals(issueId))
          ..orderBy([
            (u) =>
                OrderingTerm(expression: u.sortOrder, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Map<int, List<IssueTeam>>> getIssueTeamsForIssues(
    List<int> issueIds,
  ) async {
    if (issueIds.isEmpty) return {};
    final rows =
        await (select(attachedDatabase.issueTeams)
              ..where((t) => t.issueId.isIn(issueIds))
              ..orderBy([
                (u) => OrderingTerm(
                  expression: u.sortOrder,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();
    return _groupByIssue(rows, (row) => row.issueId);
  }

  Future<List<IssueUniverse>> getIssueUniverses(int issueId) async {
    return (select(attachedDatabase.issueUniverses)
          ..where((t) => t.issueId.equals(issueId))
          ..orderBy([
            (u) =>
                OrderingTerm(expression: u.sortOrder, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Map<int, List<IssueUniverse>>> getIssueUniversesForIssues(
    List<int> issueIds,
  ) async {
    if (issueIds.isEmpty) return {};
    final rows =
        await (select(attachedDatabase.issueUniverses)
              ..where((t) => t.issueId.isIn(issueIds))
              ..orderBy([
                (u) => OrderingTerm(
                  expression: u.sortOrder,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();
    return _groupByIssue(rows, (row) => row.issueId);
  }

  static Map<int, List<T>> _groupByIssue<T>(
    List<T> rows,
    int Function(T row) issueId,
  ) {
    final grouped = <int, List<T>>{};
    for (final row in rows) {
      grouped.putIfAbsent(issueId(row), () => <T>[]).add(row);
    }
    return grouped;
  }

  Future<List<CharacterCreator>> getCharacterCreators(int characterId) async {
    return (select(
      attachedDatabase.characterCreators,
    )..where((t) => t.characterId.equals(characterId))).get();
  }

  Future<List<CharacterTeam>> getCharacterTeams(int characterId) async {
    return (select(
      attachedDatabase.characterTeams,
    )..where((t) => t.characterId.equals(characterId))).get();
  }

  Future<List<CharacterUniverse>> getCharacterUniverses(int characterId) async {
    return (select(
      attachedDatabase.characterUniverses,
    )..where((t) => t.characterId.equals(characterId))).get();
  }

  Future<List<CreatorTeam>> getTeamCreators(int teamId) async {
    return (select(
      attachedDatabase.creatorTeams,
    )..where((t) => t.teamId.equals(teamId))).get();
  }

  Future<List<TeamUniverse>> getTeamUniverses(int teamId) async {
    return (select(
      attachedDatabase.teamUniverses,
    )..where((t) => t.teamId.equals(teamId))).get();
  }

  Future<void> clearIssueJunctions(int issueId) async {
    await (delete(
      attachedDatabase.issueCreators,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (delete(
      attachedDatabase.issueCharacters,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (delete(
      attachedDatabase.issueArcs,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (delete(
      attachedDatabase.issueTeams,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (delete(
      attachedDatabase.issueUniverses,
    )..where((t) => t.issueId.equals(issueId))).go();
    await (delete(
      attachedDatabase.issueImprints,
    )..where((t) => t.issueId.equals(issueId))).go();
  }

  Future<void> clearCharacterJunctions(int characterId) async {
    await (delete(
      attachedDatabase.characterCreators,
    )..where((t) => t.characterId.equals(characterId))).go();
    await (delete(
      attachedDatabase.characterTeams,
    )..where((t) => t.characterId.equals(characterId))).go();
    await (delete(
      attachedDatabase.characterUniverses,
    )..where((t) => t.characterId.equals(characterId))).go();
  }

  Future<void> clearTeamJunctions(int teamId) async {
    await (delete(
      attachedDatabase.creatorTeams,
    )..where((t) => t.teamId.equals(teamId))).go();
    await (delete(
      attachedDatabase.teamUniverses,
    )..where((t) => t.teamId.equals(teamId))).go();
  }
}
