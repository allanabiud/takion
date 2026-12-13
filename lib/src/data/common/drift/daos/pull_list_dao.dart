import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class PullListDao extends DatabaseAccessor<AppDatabase> {
  PullListDao(super.db);

  Future<List<PullListEntry>> getEntries({
    DateTime? fromDate,
    DateTime? toDate,
    String? status,
    int limit = 100,
    int offset = 0,
  }) {
    return _entriesQuery(
      fromDate: fromDate,
      toDate: toDate,
      status: status,
      limit: limit,
      offset: offset,
    ).get();
  }

  Stream<List<PullListEntry>> watchEntries({
    required DateTime fromDate,
    required DateTime toDate,
  }) => _entriesQuery(fromDate: fromDate, toDate: toDate).watch();

  SimpleSelectStatement<$PullListEntriesTable, PullListEntry> _entriesQuery({
    DateTime? fromDate,
    DateTime? toDate,
    String? status,
    int? limit,
    int offset = 0,
  }) {
    final query = select(attachedDatabase.pullListEntries);
    if (fromDate != null) {
      final from = DateTime(fromDate.year, fromDate.month, fromDate.day);
      query.where(
        (t) =>
            t.releaseDate.isBiggerOrEqualValue(from) | t.releaseDate.isNull(),
      );
    }
    if (toDate != null) {
      final to = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59);
      query.where(
        (t) => t.releaseDate.isSmallerOrEqualValue(to) | t.releaseDate.isNull(),
      );
    }
    if (status != null) {
      query.where((t) => t.entryStatus.equals(status));
    }
    query.orderBy([
      (t) => OrderingTerm(expression: t.releaseDate, mode: OrderingMode.asc),
      (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
    ]);
    if (limit != null) query.limit(limit, offset: offset);
    return query;
  }

  /// How many issues the user is pulling in the week (Sunday to Saturday) that
  /// [day] falls in: pull list entries, and stored issues of series they
  /// follow that are not on the list yet.
  Future<int> countPullsInWeekOf(DateTime day) async {
    final sunday = DateTime(day.year, day.month, day.day - day.weekday % 7);
    final nextSunday = DateTime(sunday.year, sunday.month, sunday.day + 7);
    String date(DateTime d) => d.toIso8601String().substring(0, 10);

    final row = await customSelect(
      """
      SELECT COUNT(*) AS pulls FROM (
        SELECT metron_issue_id FROM pull_list_entries
        WHERE entry_status = 'upcoming'
          AND release_date >= ?1 AND release_date < ?2
        UNION
        SELECT i.id FROM metron_issues i
        JOIN series_subscriptions s ON s.metron_series_id = i.series_id
          AND s.is_active = 1 AND s.deleted_at IS NULL
        WHERE substr(i.store_date, 1, 10) >= ?3
          AND substr(i.store_date, 1, 10) < ?4
          AND i.id NOT IN (
            SELECT metron_issue_id FROM pull_list_entries
            WHERE entry_status = 'skipped'
          )
      )
      """,
      variables: [
        Variable.withDateTime(sunday),
        Variable.withDateTime(nextSunday),
        Variable.withString(date(sunday)),
        Variable.withString(date(nextSunday)),
      ],
    ).getSingle();
    return row.read<int>("pulls");
  }

  Future<void> batchUpsert(List<PullListEntriesCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.pullListEntries, entries);
      for (final entry in entries) {
        if (!entry.id.present) continue;
        b.deleteWhere(
          attachedDatabase.syncMeta,
          (t) => t.key.equals("delete:pull_list_entries:${entry.id.value}"),
        );
      }
    });
  }

  /// Upserts pull list entries originating from an active subscription.
  ///
  /// An entry that is there already keeps its status, such as skipped, and is
  /// only written when its release date changed. This runs for every list of
  /// issues that is loaded.
  Future<void> upsertSubscriptionEntries(
    List<({int metronSeriesId, int metronIssueId, DateTime? releaseDate})>
    entries,
  ) async {
    if (entries.isEmpty) return;
    const localUserId = "local-user";
    final now = DateTime.now().toUtc();
    final companions = <PullListEntriesCompanion>[];

    final existingByIssue = await getByIssueIds([
      for (final item in entries) item.metronIssueId,
    ]);
    for (final item in entries) {
      final existing = existingByIssue[item.metronIssueId];
      final releaseDate = item.releaseDate ?? existing?.releaseDate;
      if (existing != null &&
          (releaseDate == null ||
              (existing.releaseDate?.isAtSameMomentAs(releaseDate) ?? false))) {
        continue;
      }
      final id = existing?.id ?? "pull-${item.metronIssueId}";
      final createdAt = existing != null
          ? existing.createdAt
          : now.toIso8601String();
      final status = existing != null ? existing.entryStatus : "upcoming";

      companions.add(
        PullListEntriesCompanion(
          id: Value(id),
          userId: const Value(localUserId),
          metronIssueId: Value(item.metronIssueId),
          metronSeriesId: Value(item.metronSeriesId),
          entryStatus: Value(status),
          releaseDate: Value(releaseDate),
          source: Value(existing?.source ?? "subscription"),
          generatedAt: Value(now.toIso8601String()),
          createdAt: Value(createdAt),
          updatedAt: Value(now.toIso8601String()),
        ),
      );
    }

    await batchUpsert(companions);
  }

  Stream<List<PullListEntry>> watchAll() {
    return select(attachedDatabase.pullListEntries).watch();
  }

  Stream<List<PullListEntry>> watchUpcoming() {
    final now = DateTime.now().toUtc();
    return (select(
      attachedDatabase.pullListEntries,
    )..where((t) => t.releaseDate.isBiggerThan(Constant(now)))).watch();
  }

  /// The status of every entry, by Metron issue ID.
  Stream<Map<int, String>> watchStatusByIssueId() {
    final entries = attachedDatabase.pullListEntries;
    return (selectOnly(
      entries,
    )..addColumns([entries.metronIssueId, entries.entryStatus])).watch().map(
      (rows) => {
        for (final row in rows)
          row.read(entries.metronIssueId)!: row.read(entries.entryStatus)!,
      },
    );
  }

  Future<PullListEntry?> getByIssueId(int metronIssueId) async {
    return (select(attachedDatabase.pullListEntries)
          ..where((t) => t.metronIssueId.equals(metronIssueId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<Map<int, PullListEntry>> getByIssueIds(
    List<int> metronIssueIds,
  ) async {
    if (metronIssueIds.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.pullListEntries,
    )..where((t) => t.metronIssueId.isIn(metronIssueIds))).get();
    return {for (final row in rows) row.metronIssueId: row};
  }

  Future<void> upsert(PullListEntriesCompanion entry) async {
    await transaction(() async {
      await into(
        attachedDatabase.pullListEntries,
      ).insertOnConflictUpdate(entry);
      if (entry.id.present) {
        await attachedDatabase.syncMetaDao.deleteByKey(
          "delete:pull_list_entries:${entry.id.value}",
        );
      }
    });
  }

  Future<void> deleteBySeriesId(int metronSeriesId) async {
    await transaction(() async {
      final entries = await (select(
        attachedDatabase.pullListEntries,
      )..where((t) => t.metronSeriesId.equals(metronSeriesId))).get();
      if (entries.isEmpty) return;
      final now = DateTime.now().toUtc().toIso8601String();
      await batch((b) {
        for (final entry in entries) {
          b.deleteWhere(
            attachedDatabase.pullListEntries,
            (t) => t.id.equals(entry.id),
          );
          b.insertAllOnConflictUpdate(attachedDatabase.syncMeta, [
            SyncMetaCompanion.insert(
              key: "delete:pull_list_entries:${entry.id}",
              value: now,
            ),
          ]);
        }
      });
    });
  }

  Future<void> deleteByIssueId(int metronIssueId) async {
    await transaction(() async {
      final existing = await getByIssueId(metronIssueId);
      if (existing != null) {
        await (delete(
          attachedDatabase.pullListEntries,
        )..where((t) => t.metronIssueId.equals(metronIssueId))).go();
        await attachedDatabase.syncMetaDao.set(
          "delete:pull_list_entries:${existing.id}",
          DateTime.now().toUtc().toIso8601String(),
        );
      }
    });
  }

  /// Reconciles entries in the given date window that were not returned in the authoritative scan.
  /// Only affects entries with [syncStatus] == 'synced'.
  Future<int> reconcileMissingInWindow({
    required DateTime storeDateAfter,
    required DateTime storeDateBefore,
    required Set<int> seenIssueIds,
  }) async {
    final entries =
        await (select(attachedDatabase.pullListEntries)..where(
              (t) =>
                  t.syncStatus.equals("synced") &
                  t.releaseDate.isBiggerOrEqualValue(storeDateAfter) &
                  t.releaseDate.isSmallerOrEqualValue(storeDateBefore),
            ))
            .get();

    final toRemove = entries
        .where((e) => !seenIssueIds.contains(e.metronIssueId))
        .toList();
    for (final e in toRemove) {
      await (delete(
        attachedDatabase.pullListEntries,
      )..where((t) => t.id.equals(e.id))).go();
    }
    return toRemove.length;
  }
}
