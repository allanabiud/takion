import "package:takion/src/domain/common/series_format.dart";
import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/drift/series_cover_query.dart";

/// A comic in the preview of a Metron reading list.
typedef ReadingListPreviewRow = ({
  int issueId,
  String? number,
  int? seriesId,
  String? seriesName,
});

/// CRUD and stream queries for the Metron catalog tables, one method family
/// per entity (issues, series, creators, characters, arcs, teams, universes,
/// publishers, imprints, reading lists) plus batched stub upserts.
class MetronEntityDao extends DatabaseAccessor<AppDatabase> {
  MetronEntityDao(super.db);

  Future<MetronIssue?> getIssue(int id) async {
    return (select(
      attachedDatabase.metronIssues,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronIssue>> getIssuesByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronIssues,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Future<List<MetronIssue>> getIssuesBySeries(int seriesId, {int limit = 200}) {
    return (select(attachedDatabase.metronIssues)
          ..where((t) => t.seriesId.equals(seriesId))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.coverDate, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .get();
  }

  Stream<List<MetronIssue>> watchIssuesBySeries(
    int seriesId, {
    int limit = 200,
  }) {
    return (select(attachedDatabase.metronIssues)
          ..where((t) => t.seriesId.equals(seriesId))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.coverDate, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .watch();
  }

  Stream<MetronIssue?> watchIssue(int id) {
    return (select(
      attachedDatabase.metronIssues,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertIssue(MetronIssuesCompanion companion) async {
    await into(attachedDatabase.metronIssues).insertOnConflictUpdate(companion);
    if (companion.seriesId.present && companion.seriesId.value != null) {
      await _recomputeSeriesCoverIfNeeded(companion.seriesId.value!);
    }
  }

  Future<void> _recomputeSeriesCoverIfNeeded(int seriesId) async {
    final series = await getSeries(seriesId);
    if (series == null) return;
    final existingCover = series.computedCoverUrl;
    if (existingCover != null && existingCover.isNotEmpty) return;
    final coverUrl = await computeSeriesCoverUrl(seriesId);
    if (coverUrl != null) {
      await (update(attachedDatabase.metronSeries)
            ..where((t) => t.id.equals(seriesId)))
          .write(MetronSeriesCompanion(computedCoverUrl: Value(coverUrl)));
    }
  }

  Future<MetronSery?> getSeries(int id) async {
    return (select(
      attachedDatabase.metronSeries,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronSery>> getSeriesByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronSeries,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Future<Map<int, int>> getSeriesIssueCounts(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronSeries,
    )..where((t) => t.id.isIn(ids))).get();
    return {
      for (final row in rows)
        if (row.issueCount != null) row.id: row.issueCount!,
    };
  }

  Stream<MetronSery?> watchSeries(int id) {
    return (select(
      attachedDatabase.metronSeries,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<List<MetronSery>> searchSeriesLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronSeries)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
            (t) =>
                OrderingTerm(expression: t.yearBegan, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronCreator>> searchCreatorsLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronCreators)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronCharacter>> searchCharactersLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronCharacters)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronPublisher>> searchPublishersLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronPublishers)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronTeam>> searchTeamsLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronTeams)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronUniverse>> searchUniversesLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronUniverses)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronImprint>> searchImprintsLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronImprints)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronArc>> searchArcsLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronArcs)
          ..where((t) => t.name.like("%$cleanQuery%"))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<MetronIssue>> searchIssuesLocally(
    String query, {
    int limit = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    final cleanQuery = query
        .trim()
        .replaceAll("%", "\\%")
        .replaceAll("_", "\\_");
    return (select(attachedDatabase.metronIssues)
          ..where(
            (t) =>
                t.number.like("%$cleanQuery%") |
                t.sku.like("%$cleanQuery%") |
                t.upc.like("%$cleanQuery%"),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.number, mode: OrderingMode.asc),
          ])
          ..limit(limit))
        .get();
  }

  Future<void> upsertSeries(MetronSeriesCompanion companion) async {
    await into(attachedDatabase.metronSeries).insertOnConflictUpdate(companion);
  }

  JoinedSelectStatement<HasResultSet, dynamic> _seriesCoverQuery(
    int seriesId,
  ) => selectSeriesCover(
    attachedDatabase,
    attachedDatabase.metronIssues,
    Constant(seriesId),
  );

  Future<String?> computeSeriesCoverUrl(int seriesId) =>
      _seriesCoverQuery(seriesId)
          .map((row) => row.read(attachedDatabase.metronIssues.imageUrl))
          .getSingleOrNull();

  /// Only emits when the cover changes, not on every write to the issue cache.
  Stream<String?> watchSeriesCoverUrl(int seriesId) =>
      _seriesCoverQuery(seriesId)
          .map((row) => row.read(attachedDatabase.metronIssues.imageUrl))
          .watchSingleOrNull()
          .distinct();

  /// Stores the issue count of a series that has none yet.
  Future<void> setIssueCountIfMissing(int seriesId, int count) =>
      (update(attachedDatabase.metronSeries)..where(
            (t) =>
                t.id.equals(seriesId) &
                (t.issueCount.isNull() | t.issueCount.isSmallerOrEqualValue(0)),
          ))
          .write(MetronSeriesCompanion(issueCount: Value(count)));

  Future<MetronCreator?> getCreator(int id) async {
    return (select(
      attachedDatabase.metronCreators,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronCreator>> getCreatorsByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronCreators,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronCreator?> watchCreator(int id) {
    return (select(
      attachedDatabase.metronCreators,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertCreator(MetronCreatorsCompanion companion) async {
    await into(
      attachedDatabase.metronCreators,
    ).insertOnConflictUpdate(companion);
  }

  Future<MetronCharacter?> getCharacter(int id) async {
    return (select(
      attachedDatabase.metronCharacters,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronCharacter>> getCharactersByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronCharacters,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronCharacter?> watchCharacter(int id) {
    return (select(
      attachedDatabase.metronCharacters,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertCharacter(MetronCharactersCompanion companion) async {
    await into(
      attachedDatabase.metronCharacters,
    ).insertOnConflictUpdate(companion);
  }

  Future<MetronArc?> getArc(int id) async {
    return (select(
      attachedDatabase.metronArcs,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronArc>> getArcsByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronArcs,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronArc?> watchArc(int id) {
    return (select(
      attachedDatabase.metronArcs,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertArc(MetronArcsCompanion companion) async {
    await into(attachedDatabase.metronArcs).insertOnConflictUpdate(companion);
  }

  Future<MetronTeam?> getTeam(int id) async {
    return (select(
      attachedDatabase.metronTeams,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronTeam>> getTeamsByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronTeams,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronTeam?> watchTeam(int id) {
    return (select(
      attachedDatabase.metronTeams,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertTeam(MetronTeamsCompanion companion) async {
    await into(attachedDatabase.metronTeams).insertOnConflictUpdate(companion);
  }

  Future<MetronUniverse?> getUniverse(int id) async {
    return (select(
      attachedDatabase.metronUniverses,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronUniverse>> getUniversesByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronUniverses,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronUniverse?> watchUniverse(int id) {
    return (select(
      attachedDatabase.metronUniverses,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertUniverse(MetronUniversesCompanion companion) async {
    await into(
      attachedDatabase.metronUniverses,
    ).insertOnConflictUpdate(companion);
  }

  Future<MetronPublisher?> getPublisher(int id) async {
    return (select(
      attachedDatabase.metronPublishers,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronPublisher>> getPublishersByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronPublishers,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronPublisher?> watchPublisher(int id) {
    return (select(
      attachedDatabase.metronPublishers,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertPublisher(MetronPublishersCompanion companion) async {
    await into(
      attachedDatabase.metronPublishers,
    ).insertOnConflictUpdate(companion);
  }

  Future<MetronImprint?> getImprint(int id) async {
    return (select(
      attachedDatabase.metronImprints,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Map<int, MetronImprint>> getImprintsByIds(List<int> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.metronImprints,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<MetronImprint?> watchImprint(int id) {
    return (select(
      attachedDatabase.metronImprints,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertImprint(MetronImprintsCompanion companion) async {
    await into(
      attachedDatabase.metronImprints,
    ).insertOnConflictUpdate(companion);
  }

  Future<MetronReadingList?> getMetronReadingList(int id) async {
    return (select(
      attachedDatabase.metronReadingLists,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<MetronReadingList?> watchMetronReadingList(int id) {
    return (select(
      attachedDatabase.metronReadingLists,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<void> upsertMetronReadingList(
    MetronReadingListsCompanion companion,
  ) async {
    await into(
      attachedDatabase.metronReadingLists,
    ).insertOnConflictUpdate(companion);
  }

  Future<List<MetronReadingListItem>> getMetronReadingListItems(
    int listId,
  ) async {
    return (select(attachedDatabase.metronReadingListItems)
          ..where((t) => t.listId.equals(listId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.order, mode: OrderingMode.asc),
          ]))
        .get();
  }

  /// The first comics of a Metron reading list, as far as they are stored.
  Stream<List<ReadingListPreviewRow>> watchReadingListPreview(
    int listId, {
    int limit = 3,
  }) {
    final db = attachedDatabase;
    return db
        .customSelect(
          """
          SELECT r.target_id, i.number, i.series_id, s.name
          FROM metron_reading_list_items r
          LEFT JOIN metron_issues i ON i.id = r.target_id
          LEFT JOIN metron_series s ON s.id = i.series_id
          WHERE r.list_id = ?
          ORDER BY r."order"
          LIMIT ?
          """,
          variables: [Variable(listId), Variable(limit)],
          readsFrom: {
            db.metronReadingListItems,
            db.metronIssues,
            db.metronSeries,
          },
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              (
                issueId: row.read<int>("target_id"),
                number: row.readNullable<String>("number"),
                seriesId: row.readNullable<int>("series_id"),
                seriesName: row.readNullable<String>("name"),
              ),
          ],
        );
  }

  /// Stores what a brief mention of an issue says about it, without losing
  /// anything already known.
  Future<void> upsertIssueStub(
    int id,
    int? seriesId,
    String number,
    String? imageUrl, {
    DateTime? storeDate,
    DateTime? coverDate,
    String? coverHash,
  }) async {
    await into(attachedDatabase.metronIssues).insertOnConflictUpdate(
      MetronIssuesCompanion(
        id: Value(id),
        number: Value(number),
        seriesId: Value.absentIfNull(seriesId),
        imageUrl: Value.absentIfNull(imageUrl),
        storeDate: Value.absentIfNull(storeDate?.toIso8601String()),
        coverDate: Value.absentIfNull(coverDate?.toIso8601String()),
        coverHash: Value.absentIfNull(coverHash),
      ),
    );
    if (seriesId != null) {
      await _recomputeSeriesCoverIfNeeded(seriesId);
    }
  }

  /// Adds the series that are not stored yet. Syncs use this to keep the names
  /// Metron sends along, so that lists do not have to look them up.
  Future<void> addMissingSeries(
    Iterable<({int id, String name, int? volume, int? yearBegan})> series,
  ) async {
    final byId = {
      for (final s in series)
        if (s.id > 0 && s.name.isNotEmpty && s.name != "Unknown Series")
          s.id: s,
    };
    if (byId.isEmpty) return;
    final table = attachedDatabase.metronSeries;
    final known =
        await (selectOnly(table)
              ..addColumns([table.id])
              ..where(table.id.isIn(byId.keys)))
            .map((row) => row.read(table.id))
            .get();
    known.forEach(byId.remove);
    if (byId.isEmpty) return;
    await batch(
      (b) => b.insertAll(table, [
        for (final s in byId.values)
          MetronSeriesCompanion.insert(
            id: Value(s.id),
            name: s.name,
            volume: Value(s.volume),
            yearBegan: Value(s.yearBegan),
          ),
      ], mode: InsertMode.insertOrIgnore),
    );
  }

  /// Like [addMissingSeries], for issues. A known issue without a cover gets
  /// the one that came with it.
  Future<void> addMissingIssues(
    Iterable<
      ({
        int id,
        int seriesId,
        String number,
        String? coverDate,
        String? storeDate,
        String? imageUrl,
      })
    >
    issues,
  ) async {
    final byId = {
      for (final issue in issues)
        if (issue.id > 0 && issue.number.isNotEmpty) issue.id: issue,
    };
    if (byId.isEmpty) return;
    final table = attachedDatabase.metronIssues;
    final known =
        await (selectOnly(table)
              ..addColumns([table.id, table.imageUrl])
              ..where(table.id.isIn(byId.keys)))
            .map((row) => (row.read(table.id), row.read(table.imageUrl)))
            .get();
    final newCovers = <int, String>{};
    for (final (id, cover) in known) {
      final newCover = byId.remove(id)?.imageUrl;
      if (id != null && cover == null && newCover != null) {
        newCovers[id] = newCover;
      }
    }
    if (byId.isEmpty && newCovers.isEmpty) return;
    await batch((b) {
      for (final MapEntry(key: id, value: cover) in newCovers.entries) {
        b.update(
          table,
          MetronIssuesCompanion(imageUrl: Value(cover)),
          where: (row) => row.id.equals(id),
        );
      }
      b.insertAll(table, [
        for (final issue in byId.values)
          MetronIssuesCompanion.insert(
            id: Value(issue.id),
            number: issue.number,
            seriesId: Value(issue.seriesId > 0 ? issue.seriesId : null),
            coverDate: Value(issue.coverDate),
            storeDate: Value(issue.storeDate),
            imageUrl: Value(issue.imageUrl),
          ),
      ], mode: InsertMode.insertOrIgnore);
    });
  }

  Future<void> upsertSeriesStub(
    int id,
    String name, {
    int? publisherId,
    int? yearBegan,
    int? yearEnd,
    int? volume,
    int? issueCount,
    String? modified,
  }) async {
    await into(attachedDatabase.metronSeries).insertOnConflictUpdate(
      MetronSeriesCompanion(
        id: Value(id),
        name: Value(name),
        publisherId: Value(publisherId),
        yearBegan: Value(yearBegan),
        yearEnd: Value(yearEnd),
        volume: Value(volume),
        issueCount: Value(issueCount),
        modified: Value(modified),
        isFullyHydrated: const Value(false),
      ),
    );
  }

  Future<void> upsertCharacterStubsBatch(
    List<MetronCharactersCompanion> stubs,
  ) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronCharacters,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<void> upsertCreatorStubsBatch(
    List<MetronCreatorsCompanion> stubs,
  ) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronCreators,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<void> upsertArcStubsBatch(List<MetronArcsCompanion> stubs) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronArcs,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<void> upsertTeamStubsBatch(List<MetronTeamsCompanion> stubs) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronTeams,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<void> upsertUniverseStubsBatch(
    List<MetronUniversesCompanion> stubs,
  ) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronUniverses,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  /// Adds the format to names from lists, which Metron sends without some of
  /// them, where the type of the series is known.
  Future<List<MetronSeriesCompanion>> withKnownFormats(
    List<MetronSeriesCompanion> series,
  ) async {
    final table = attachedDatabase.metronSeries;
    final types = {
      for (final row
          in await (selectOnly(table)
                ..addColumns([table.id, table.seriesTypeName])
                ..where(
                  table.seriesTypeName.isNotNull() &
                      table.id.isIn([for (final item in series) item.id.value]),
                ))
              .get())
        row.read(table.id)!: row.read(table.seriesTypeName),
    };
    return [
      for (final item in series)
        types[item.id.value] == null
            ? item
            : item.copyWith(
                name: Value(
                  titleWithFormat(item.name.value, types[item.id.value]),
                ),
              ),
    ];
  }

  Future<void> upsertIssueStubsBatch(List<MetronIssuesCompanion> stubs) async {
    if (stubs.isEmpty) return;
    final affectedSeriesIds = <int>{};
    for (final stub in stubs) {
      if (stub.seriesId.present && stub.seriesId.value != null) {
        affectedSeriesIds.add(stub.seriesId.value!);
      }
    }
    await transaction(() async {
      await batch((b) {
        for (final stub in stubs) {
          b.insert(
            attachedDatabase.metronIssues,
            stub,
            onConflict: DoUpdate(
              (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
            ),
          );
        }
      });
      for (final seriesId in affectedSeriesIds) {
        await _recomputeSeriesCoverIfNeeded(seriesId);
      }
    });
  }

  Future<void> upsertSeriesStubsBatch(List<MetronSeriesCompanion> stubs) async {
    if (stubs.isEmpty) return;
    await transaction(() async {
      final titled = await withKnownFormats(stubs);
      await batch((b) {
        for (final stub in titled) {
          b.insert(
            attachedDatabase.metronSeries,
            stub,
            onConflict: DoUpdate(
              (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
            ),
          );
        }
      });
    });
  }

  Future<void> upsertPublisherStubsBatch(
    List<MetronPublishersCompanion> stubs,
  ) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronPublishers,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<void> upsertImprintStubsBatch(
    List<MetronImprintsCompanion> stubs,
  ) async {
    if (stubs.isEmpty) return;
    await batch((b) {
      for (final stub in stubs) {
        b.insert(
          attachedDatabase.metronImprints,
          stub,
          onConflict: DoUpdate(
            (_) => stub.copyWith(isFullyHydrated: const Value.absent()),
          ),
        );
      }
    });
  }

  Future<Map<int, String>> getAllSeriesNames() async {
    final rows =
        await (selectOnly(attachedDatabase.metronSeries)..addColumns([
              attachedDatabase.metronSeries.id,
              attachedDatabase.metronSeries.name,
            ]))
            .get();
    return {
      for (final row in rows)
        row.read(attachedDatabase.metronSeries.id)!:
            row.read(attachedDatabase.metronSeries.name) ?? "",
    };
  }

  Future<Map<int, String>> getAllPublisherNames() async {
    final rows =
        await (selectOnly(attachedDatabase.metronPublishers)..addColumns([
              attachedDatabase.metronPublishers.id,
              attachedDatabase.metronPublishers.name,
            ]))
            .get();
    return {
      for (final row in rows)
        row.read(attachedDatabase.metronPublishers.id)!:
            row.read(attachedDatabase.metronPublishers.name) ?? "",
    };
  }

  Future<Map<int, String>> getAllCharacterNames() async {
    final rows =
        await (selectOnly(attachedDatabase.metronCharacters)..addColumns([
              attachedDatabase.metronCharacters.id,
              attachedDatabase.metronCharacters.name,
            ]))
            .get();
    return {
      for (final row in rows)
        row.read(attachedDatabase.metronCharacters.id)!:
            row.read(attachedDatabase.metronCharacters.name) ?? "",
    };
  }

  Future<Map<int, String>> getAllCreatorNames() async {
    final rows =
        await (selectOnly(attachedDatabase.metronCreators)..addColumns([
              attachedDatabase.metronCreators.id,
              attachedDatabase.metronCreators.name,
            ]))
            .get();
    return {
      for (final row in rows)
        row.read(attachedDatabase.metronCreators.id)!:
            row.read(attachedDatabase.metronCreators.name) ?? "",
    };
  }

  Future<Map<int, String>> getAllImprintNames() async {
    final rows =
        await (selectOnly(attachedDatabase.metronImprints)..addColumns([
              attachedDatabase.metronImprints.id,
              attachedDatabase.metronImprints.name,
            ]))
            .get();
    return {
      for (final row in rows)
        row.read(attachedDatabase.metronImprints.id)!:
            row.read(attachedDatabase.metronImprints.name) ?? "",
    };
  }
}
