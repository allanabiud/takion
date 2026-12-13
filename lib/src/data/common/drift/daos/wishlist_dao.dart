import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/drift/series_cover_query.dart";
import "package:takion/src/data/common/drift/daos/library_item_dao.dart";

part "wishlist_dao.g.dart";

@DriftAccessor(tables: [WishlistItems])
class WishlistDao extends DatabaseAccessor<AppDatabase>
    with _$WishlistDaoMixin {
  WishlistDao(super.db);

  Stream<List<WishlistItem>> watchAll() =>
      _active().watch().map(_withSeriesNames);

  Stream<List<WishlistItem>> watchBySeries(int seriesId) =>
      (_active()..where(wishlistItems.seriesId.equals(seriesId))).watch().map(
        _withSeriesNames,
      );

  JoinedSelectStatement<HasResultSet, dynamic> _active() {
    final series = attachedDatabase.metronSeries;
    return select(wishlistItems).join([
        leftOuterJoin(
          series,
          series.id.equalsExp(wishlistItems.seriesId),
          useColumns: false,
        ),
      ])
      ..addColumns([series.name])
      ..where(wishlistItems.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.asc(wishlistItems.priority),
        OrderingTerm.desc(wishlistItems.addedOn),
      ]);
  }

  /// The name saved with an item is the one Metron sent for it, which does not
  /// say whether it is a collected edition.
  List<WishlistItem> _withSeriesNames(List<TypedResult> rows) => [
    for (final row in rows)
      row
          .readTable(wishlistItems)
          .copyWith(seriesName: row.read(attachedDatabase.metronSeries.name)),
  ];

  Stream<WishlistItem?> watchItem(int id) {
    return (select(
      wishlistItems,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<List<WishlistItem>> getAll() async =>
      _withSeriesNames(await _active().get());

  Future<WishlistItem?> getById(int id) {
    return (select(
      wishlistItems,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<WishlistItem?> getByIssueId(int issueId) async {
    final results = await (select(
      wishlistItems,
    )..where((t) => t.issueId.equals(issueId) & t.deletedAt.isNull())).get();
    return results.isEmpty ? null : results.first;
  }

  /// Set [includeDeleted] to also get items whose removal has not been sent.
  Future<List<WishlistItem>> getByIssueIds(
    List<int> issueIds, {
    bool includeDeleted = false,
  }) {
    if (issueIds.isEmpty) return Future.value([]);
    final query = select(wishlistItems)..where((t) => t.issueId.isIn(issueIds));
    if (!includeDeleted) query.where((t) => t.deletedAt.isNull());
    return query.get();
  }

  Future<int> getItemCount() async {
    final countExp = wishlistItems.id.count();
    final query = selectOnly(wishlistItems)
      ..addColumns([countExp])
      ..where(wishlistItems.deletedAt.isNull());
    final result = await query.map((row) => row.read(countExp)).getSingle();
    return result ?? 0;
  }

  Future<List<WishlistItem>> getBySyncStatus(String syncStatus) {
    return (select(
      wishlistItems,
    )..where((t) => t.syncStatus.equals(syncStatus))).get();
  }

  Stream<Map<int, String>> watchSyncStatusSummaryBySeries() {
    return watchAll().map((items) {
      final result = <int, String>{};
      for (final item in items) {
        final seriesId = item.seriesId;
        final status = item.syncStatus;
        final existing = result[seriesId];
        if (existing == null) {
          result[seriesId] = status;
        } else if (existing == "synced" && status != "synced") {
          result[seriesId] = status;
        } else if (existing == "pending" && status == "failed") {
          result[seriesId] = status;
        }
      }
      return result;
    });
  }

  Future<WishlistItem?> getByLocalId(String localId) => (select(
    wishlistItems,
  )..where((t) => t.localId.equals(localId))).getSingleOrNull();

  Future<void> applyOptimisticDelete(int id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (update(wishlistItems)..where((t) => t.id.equals(id))).write(
      WishlistItemsCompanion(
        deletedAt: Value(now),
        syncStatus: const Value("pending"),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> applyOptimisticDeleteByIssueId(int issueId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (update(
      wishlistItems,
    )..where((t) => t.issueId.equals(issueId))).write(
      WishlistItemsCompanion(
        deletedAt: Value(now),
        syncStatus: const Value("pending"),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> upsert(WishlistItemsCompanion item) {
    return into(wishlistItems).insertOnConflictUpdate(item);
  }

  Future<void> batchUpsert(List<WishlistItemsCompanion> items) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(wishlistItems, items);
    });
  }

  Future<int> deleteById(int id) {
    return (delete(wishlistItems)..where((t) => t.id.equals(id))).go();
  }

  Future<int> deleteByIssueId(int issueId) {
    return (delete(
      wishlistItems,
    )..where((t) => t.issueId.equals(issueId))).go();
  }

  Future<int> batchDeleteByIds(List<int> ids) {
    if (ids.isEmpty) return Future.value(0);
    return (delete(wishlistItems)..where((t) => t.id.isIn(ids))).go();
  }

  Future<int> batchDeleteByIssueIds(List<int> issueIds) {
    if (issueIds.isEmpty) return Future.value(0);
    return (delete(wishlistItems)..where((t) => t.issueId.isIn(issueIds))).go();
  }

  Future<int> clearAll() {
    return delete(wishlistItems).go();
  }

  /// Removes local synced wishlist items that were missing from complete snapshot [scanId].
  /// Preserves pending local operations.
  Future<int> reconcileMissingFromScan(String scanId) async {
    final missing =
        await (select(wishlistItems)..where(
              (t) =>
                  t.syncStatus.equals("synced") &
                  t.deletedAt.isNull() &
                  (t.lastSeenScanId.isNull() |
                      t.lastSeenScanId.equals(scanId).not()),
            ))
            .get();

    for (final item in missing) {
      await deleteById(item.id);
    }
    return missing.length;
  }

  Future<void> updateSyncStatusByIssueId(int issueId, String syncStatus) async {
    await (update(wishlistItems)..where((t) => t.issueId.equals(issueId)))
        .write(WishlistItemsCompanion(syncStatus: Value(syncStatus)));
  }

  Future<List<SeriesSummaryDataRow>> getSeriesSummaries() async {
    final countCol = attachedDatabase.wishlistItems.id.count();
    // The name saved with the item, for series that are not stored.
    final savedNameCol = attachedDatabase.wishlistItems.seriesName.max();
    final coverUrlCol = seriesCoverOrFallback(
      attachedDatabase,
      attachedDatabase.wishlistItems.seriesId,
    );
    final query = selectOnly(attachedDatabase.wishlistItems)
      ..addColumns([
        attachedDatabase.wishlistItems.seriesId,
        countCol,
        savedNameCol,
        attachedDatabase.metronSeries.name,
        attachedDatabase.metronSeries.volume,
        attachedDatabase.metronSeries.yearBegan,
        attachedDatabase.metronSeries.issueCount,
        coverUrlCol,
      ])
      ..join([
        leftOuterJoin(
          attachedDatabase.metronSeries,
          attachedDatabase.metronSeries.id.equalsExp(
            attachedDatabase.wishlistItems.seriesId,
          ),
        ),
      ]);

    query.where(
      attachedDatabase.wishlistItems.seriesId.isBiggerThanValue(0) &
          attachedDatabase.wishlistItems.deletedAt.isNull(),
    );
    query.groupBy([attachedDatabase.wishlistItems.seriesId]);

    final rows = await query.get();

    return rows.map((row) {
      final seriesId = row.read(attachedDatabase.wishlistItems.seriesId) ?? 0;
      final name =
          row.read(attachedDatabase.metronSeries.name) ??
          row.read(savedNameCol);
      final vol = row.read(attachedDatabase.metronSeries.volume);
      final year = row.read(attachedDatabase.metronSeries.yearBegan);
      final totalIssues = row.read(attachedDatabase.metronSeries.issueCount);
      final coverUrl = row.read(coverUrlCol);
      final catCount = row.read(countCol) ?? 0;

      return SeriesSummaryDataRow(
        seriesId: seriesId,
        seriesName:
            (name != null && name.isNotEmpty && name != "Unknown Series")
            ? name
            : "Series $seriesId",
        volume: vol,
        yearBegan: year,
        issueCount: totalIssues,
        computedCoverUrl: coverUrl,
        categoryCount: catCount,
      );
    }).toList();
  }
}
