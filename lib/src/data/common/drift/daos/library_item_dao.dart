import "package:drift/drift.dart";
import "package:flutter/foundation.dart" show listEquals;
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/drift/series_cover_query.dart";

class LibraryItemStatusRow {
  const LibraryItemStatusRow({
    required this.metronIssueId,
    required this.ownershipStatus,
    required this.isRead,
    required this.rating,
    this.syncStatus = "synced",
  });

  final int metronIssueId;
  final String ownershipStatus;
  final bool isRead;
  final int? rating;
  final String syncStatus;
}

class HydratedLibraryItemRow {
  const HydratedLibraryItemRow({
    required this.libraryItem,
    this.issue,
    this.series,
  });

  final LibraryItem libraryItem;
  final MetronIssue? issue;
  final MetronSery? series;
}

class SeriesSummaryItem {
  const SeriesSummaryItem({
    required this.seriesId,
    required this.seriesName,
    this.volume,
    this.yearBegan,
    this.issueCount,
    this.computedCoverUrl,
    required this.ownedCount,
    required this.readCount,
    this.isSubscribed = false,
  });

  final int seriesId;
  final String seriesName;
  final int? volume;
  final int? yearBegan;
  final int? issueCount;
  final String? computedCoverUrl;
  final int ownedCount;
  final int readCount;
  final bool isSubscribed;
}

class SeriesSummaryDataRow {
  const SeriesSummaryDataRow({
    required this.seriesId,
    required this.seriesName,
    this.volume,
    this.yearBegan,
    this.issueCount,
    this.computedCoverUrl,
    required this.categoryCount,
  });

  final int seriesId;
  final String seriesName;
  final int? volume;
  final int? yearBegan;
  final int? issueCount;
  final String? computedCoverUrl;
  final int categoryCount;
}

class LibraryItemDao extends DatabaseAccessor<AppDatabase> {
  LibraryItemDao(super.db);

  /// How many issues of each series are owned and read. One query for all
  /// series, so a list does not need one for each of its rows.
  Stream<Map<int, ({int owned, int read})>> watchSeriesProgress() {
    final items = attachedDatabase.libraryItems;
    final owned = items.id.count(filter: items.ownershipStatus.equals("owned"));
    final read = items.id.count(filter: items.isRead.equals(true));
    final query = selectOnly(items)
      ..addColumns([items.metronSeriesId, owned, read])
      ..where(
        items.metronSeriesId.isBiggerThanValue(0) & items.deletedAt.isNull(),
      )
      ..groupBy([items.metronSeriesId]);
    return query.watch().map(
      (rows) => {
        for (final row in rows)
          row.read(items.metronSeriesId)!: (
            owned: row.read(owned) ?? 0,
            read: row.read(read) ?? 0,
          ),
      },
    );
  }

  Stream<List<SeriesSummaryItem>> watchSeriesSummaries({
    String? ownershipStatus,
    bool? isRead,
  }) {
    final ownedCountCol = attachedDatabase.libraryItems.id.count(
      filter: attachedDatabase.libraryItems.ownershipStatus.equals("owned"),
    );
    final readCountCol = attachedDatabase.libraryItems.id.count(
      filter: attachedDatabase.libraryItems.isRead.equals(true),
    );
    final subCountCol = attachedDatabase.seriesSubscriptions.id.count(
      filter: attachedDatabase.seriesSubscriptions.isActive.equals(true),
    );

    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([
        attachedDatabase.libraryItems.metronSeriesId,
        ownedCountCol,
        readCountCol,
        subCountCol,
        attachedDatabase.metronSeries.name,
        attachedDatabase.metronSeries.volume,
        attachedDatabase.metronSeries.yearBegan,
        attachedDatabase.metronSeries.issueCount,
        attachedDatabase.metronSeries.computedCoverUrl,
      ])
      ..join([
        leftOuterJoin(
          attachedDatabase.metronSeries,
          attachedDatabase.metronSeries.id.equalsExp(
            attachedDatabase.libraryItems.metronSeriesId,
          ),
        ),
        leftOuterJoin(
          attachedDatabase.seriesSubscriptions,
          attachedDatabase.seriesSubscriptions.metronSeriesId.equalsExp(
            attachedDatabase.libraryItems.metronSeriesId,
          ),
        ),
      ]);

    if (ownershipStatus != null) {
      query.where(
        attachedDatabase.libraryItems.ownershipStatus.equals(ownershipStatus),
      );
    }
    if (isRead != null) {
      query.where(attachedDatabase.libraryItems.isRead.equals(isRead));
    }

    query.where(
      attachedDatabase.libraryItems.metronSeriesId.isBiggerThanValue(0) &
          attachedDatabase.libraryItems.deletedAt.isNull(),
    );
    query.groupBy([attachedDatabase.libraryItems.metronSeriesId]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final seriesId =
            row.read(attachedDatabase.libraryItems.metronSeriesId) ?? 0;
        final name = row.read(attachedDatabase.metronSeries.name);
        final vol = row.read(attachedDatabase.metronSeries.volume);
        final year = row.read(attachedDatabase.metronSeries.yearBegan);
        final totalIssues = row.read(attachedDatabase.metronSeries.issueCount);
        final coverUrl = row.read(
          attachedDatabase.metronSeries.computedCoverUrl,
        );
        final ownedCount = row.read(ownedCountCol) ?? 0;
        final readCount = row.read(readCountCol) ?? 0;
        final subCount = row.read(subCountCol) ?? 0;

        return SeriesSummaryItem(
          seriesId: seriesId,
          seriesName: (name != null && name.isNotEmpty)
              ? name
              : "Series $seriesId",
          volume: vol,
          yearBegan: year,
          issueCount: totalIssues,
          computedCoverUrl: coverUrl,
          ownedCount: ownedCount,
          readCount: readCount,
          isSubscribed: subCount > 0,
        );
      }).toList();
    });
  }

  /// Series in the library or wishlist whose name is not stored. Only emits
  /// when they change.
  Stream<List<int>> watchUnnamedSeriesIds() => customSelect(
    """
            SELECT series_id FROM (
              SELECT metron_series_id AS series_id FROM library_items
              WHERE deleted_at IS NULL
              UNION
              SELECT series_id FROM wishlist_items WHERE deleted_at IS NULL
            )
            WHERE series_id > 0 AND NOT EXISTS (
              SELECT 1 FROM metron_series s WHERE s.id = series_id AND s.name <> ''
            )
            ORDER BY series_id
            """,
    readsFrom: {
      attachedDatabase.libraryItems,
      attachedDatabase.wishlistItems,
      attachedDatabase.metronSeries,
    },
  ).map((row) => row.read<int>("series_id")).watch().distinct(listEquals);

  Future<List<SeriesSummaryDataRow>> getSeriesSummariesByCategory({
    String? ownershipStatus,
    bool? isRead,
    bool? isUnrated,
  }) async {
    final countCol = attachedDatabase.libraryItems.id.count();
    final coverUrlCol = seriesCoverOrFallback(
      attachedDatabase,
      attachedDatabase.libraryItems.metronSeriesId,
    );
    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([
        attachedDatabase.libraryItems.metronSeriesId,
        countCol,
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
            attachedDatabase.libraryItems.metronSeriesId,
          ),
        ),
      ]);

    if (ownershipStatus != null) {
      query.where(
        attachedDatabase.libraryItems.ownershipStatus.equals(ownershipStatus),
      );
    }
    if (isRead != null) {
      query.where(attachedDatabase.libraryItems.isRead.equals(isRead));
    }
    if (isUnrated == true) {
      query.where(
        attachedDatabase.libraryItems.rating.isNull() |
            attachedDatabase.libraryItems.rating.isSmallerOrEqualValue(0),
      );
    }

    query.where(
      attachedDatabase.libraryItems.metronSeriesId.isBiggerThanValue(0) &
          attachedDatabase.libraryItems.deletedAt.isNull(),
    );
    query.groupBy([attachedDatabase.libraryItems.metronSeriesId]);

    final rows = await query.get();

    return rows.map((row) {
      final seriesId =
          row.read(attachedDatabase.libraryItems.metronSeriesId) ?? 0;
      final name = row.read(attachedDatabase.metronSeries.name);
      final vol = row.read(attachedDatabase.metronSeries.volume);
      final year = row.read(attachedDatabase.metronSeries.yearBegan);
      final totalIssues = row.read(attachedDatabase.metronSeries.issueCount);
      final coverUrl = row.read(coverUrlCol);
      final catCount = row.read(countCol) ?? 0;

      return SeriesSummaryDataRow(
        seriesId: seriesId,
        seriesName: (name != null && name.isNotEmpty)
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

  Future<List<LibraryItem>> getItems({
    String? ownershipStatus,
    bool? isRead,
    int limit = 50,
    int offset = 0,
  }) async {
    final query = select(attachedDatabase.libraryItems)
      ..where((t) => t.deletedAt.isNull());
    if (ownershipStatus != null) {
      query.where((t) => t.ownershipStatus.equals(ownershipStatus));
    }
    if (isRead != null) {
      query.where((t) => t.isRead.equals(isRead));
    }
    query.orderBy([
      (t) => OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
    ]);
    query.limit(limit, offset: offset);
    return query.get();
  }

  Future<List<LibraryItem>> getItemsAfter({
    String? ownershipStatus,
    bool? isRead,
    required String cursorUpdatedAt,
    required String cursorId,
    int limit = 50,
  }) async {
    final query = select(attachedDatabase.libraryItems)
      ..where((t) => t.deletedAt.isNull());
    if (ownershipStatus != null) {
      query.where((t) => t.ownershipStatus.equals(ownershipStatus));
    }
    if (isRead != null) {
      query.where((t) => t.isRead.equals(isRead));
    }
    query.where(
      (t) =>
          (t.updatedAt.equals(cursorUpdatedAt) &
              t.id.isBiggerThan(Constant(cursorId))) |
          t.updatedAt.isBiggerThan(Constant(cursorUpdatedAt)),
    );
    query.orderBy([
      (t) => OrderingTerm(expression: t.updatedAt, mode: OrderingMode.asc),
      (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
    ]);
    query.limit(limit);
    return query.get();
  }

  Stream<List<LibraryItem>> watchByOwnershipStatus(String ownershipStatus) {
    return (select(attachedDatabase.libraryItems)..where(
          (t) =>
              t.ownershipStatus.equals(ownershipStatus) & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Stream<List<LibraryItem>> watchByIsRead(bool isRead) {
    return (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.isRead.equals(isRead) & t.deletedAt.isNull())).watch();
  }

  Stream<List<HydratedLibraryItemRow>> watchHydratedItems({
    String? ownershipStatus,
    bool? isRead,
    bool? isUnrated,
    int? seriesId,
  }) {
    final query = select(attachedDatabase.libraryItems).join([
      leftOuterJoin(
        attachedDatabase.metronIssues,
        attachedDatabase.metronIssues.id.equalsExp(
          attachedDatabase.libraryItems.metronIssueId,
        ),
      ),
      leftOuterJoin(
        attachedDatabase.metronSeries,
        attachedDatabase.metronSeries.id.equalsExp(
          attachedDatabase.libraryItems.metronSeriesId,
        ),
      ),
    ])..where(attachedDatabase.libraryItems.deletedAt.isNull());

    if (seriesId != null) {
      query.where(
        attachedDatabase.libraryItems.metronSeriesId.equals(seriesId),
      );
    }
    if (ownershipStatus != null) {
      query.where(
        attachedDatabase.libraryItems.ownershipStatus.equals(ownershipStatus),
      );
    }
    if (isRead != null) {
      query.where(attachedDatabase.libraryItems.isRead.equals(isRead));
    }
    if (isUnrated == true) {
      query.where(
        attachedDatabase.libraryItems.rating.isNull() |
            attachedDatabase.libraryItems.rating.isSmallerOrEqualValue(0),
      );
    }

    query.orderBy([
      OrderingTerm(
        expression: attachedDatabase.libraryItems.updatedAt,
        mode: OrderingMode.desc,
      ),
      OrderingTerm(
        expression: attachedDatabase.libraryItems.id,
        mode: OrderingMode.desc,
      ),
    ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        return HydratedLibraryItemRow(
          libraryItem: row.readTable(attachedDatabase.libraryItems),
          issue: row.readTableOrNull(attachedDatabase.metronIssues),
          series: row.readTableOrNull(attachedDatabase.metronSeries),
        );
      }).toList();
    });
  }

  Future<List<HydratedLibraryItemRow>> getHydratedItems({
    String? ownershipStatus,
    bool? isRead,
    bool? isUnrated,
    int? limit,
    int? offset,
  }) async {
    final query = select(attachedDatabase.libraryItems).join([
      leftOuterJoin(
        attachedDatabase.metronIssues,
        attachedDatabase.metronIssues.id.equalsExp(
          attachedDatabase.libraryItems.metronIssueId,
        ),
      ),
      leftOuterJoin(
        attachedDatabase.metronSeries,
        attachedDatabase.metronSeries.id.equalsExp(
          attachedDatabase.libraryItems.metronSeriesId,
        ),
      ),
    ])..where(attachedDatabase.libraryItems.deletedAt.isNull());

    if (ownershipStatus != null) {
      query.where(
        attachedDatabase.libraryItems.ownershipStatus.equals(ownershipStatus),
      );
    }
    if (isRead != null) {
      query.where(attachedDatabase.libraryItems.isRead.equals(isRead));
    }
    if (isUnrated == true) {
      query.where(
        attachedDatabase.libraryItems.rating.isNull() |
            attachedDatabase.libraryItems.rating.isSmallerOrEqualValue(0),
      );
    }

    query.orderBy([
      OrderingTerm(
        expression: attachedDatabase.libraryItems.updatedAt,
        mode: OrderingMode.desc,
      ),
      OrderingTerm(
        expression: attachedDatabase.libraryItems.id,
        mode: OrderingMode.desc,
      ),
    ]);

    if (limit != null) {
      query.limit(limit, offset: offset);
    }

    final rows = await query.get();
    return rows.map((row) {
      return HydratedLibraryItemRow(
        libraryItem: row.readTable(attachedDatabase.libraryItems),
        issue: row.readTableOrNull(attachedDatabase.metronIssues),
        series: row.readTableOrNull(attachedDatabase.metronSeries),
      );
    }).toList();
  }

  Future<List<LibraryItemStatusRow>> getStatusRows() async {
    final query = selectOnly(attachedDatabase.libraryItems)
      ..where(attachedDatabase.libraryItems.deletedAt.isNull())
      ..addColumns([
        attachedDatabase.libraryItems.metronIssueId,
        attachedDatabase.libraryItems.ownershipStatus,
        attachedDatabase.libraryItems.isRead,
        attachedDatabase.libraryItems.rating,
        attachedDatabase.libraryItems.syncStatus,
      ]);
    final rows = await query.get();
    return [
      for (final row in rows)
        LibraryItemStatusRow(
          metronIssueId:
              row.read(attachedDatabase.libraryItems.metronIssueId) ?? 0,
          ownershipStatus:
              row.read(attachedDatabase.libraryItems.ownershipStatus) ??
              "notOwned",
          isRead: row.read(attachedDatabase.libraryItems.isRead) ?? false,
          rating: row.read(attachedDatabase.libraryItems.rating),
          syncStatus:
              row.read(attachedDatabase.libraryItems.syncStatus) ?? "synced",
        ),
    ];
  }

  Stream<List<LibraryItemStatusRow>> watchStatusRows() {
    final query = selectOnly(attachedDatabase.libraryItems)
      ..where(attachedDatabase.libraryItems.deletedAt.isNull())
      ..addColumns([
        attachedDatabase.libraryItems.metronIssueId,
        attachedDatabase.libraryItems.ownershipStatus,
        attachedDatabase.libraryItems.isRead,
        attachedDatabase.libraryItems.rating,
        attachedDatabase.libraryItems.syncStatus,
      ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          LibraryItemStatusRow(
            metronIssueId:
                row.read(attachedDatabase.libraryItems.metronIssueId) ?? 0,
            ownershipStatus:
                row.read(attachedDatabase.libraryItems.ownershipStatus) ??
                "notOwned",
            isRead: row.read(attachedDatabase.libraryItems.isRead) ?? false,
            rating: row.read(attachedDatabase.libraryItems.rating),
            syncStatus:
                row.read(attachedDatabase.libraryItems.syncStatus) ?? "synced",
          ),
      ],
    );
  }

  /// Items known to be in the Metron collection, including ones whose removal
  /// has not been sent yet.
  Future<int> countItemsOnMetron() async {
    final count = countAll();
    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([count])
      ..where(attachedDatabase.libraryItems.metronCollectionId.isNotNull());
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> getItemCount({String? ownershipStatus}) async {
    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([countAll()])
      ..where(attachedDatabase.libraryItems.deletedAt.isNull());
    if (ownershipStatus != null) {
      query.where(
        attachedDatabase.libraryItems.ownershipStatus.equals(ownershipStatus),
      );
    }
    final result = await query.getSingle();
    return result.read(countAll()) as int;
  }

  Future<int> getOwnedCountBySeries(int metronSeriesId) async {
    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([countAll()])
      ..where(
        attachedDatabase.libraryItems.metronSeriesId.equals(metronSeriesId) &
            attachedDatabase.libraryItems.ownershipStatus.equals("owned") &
            attachedDatabase.libraryItems.deletedAt.isNull(),
      );
    final result = await query.getSingle();
    return result.read(countAll()) as int;
  }

  Future<Map<int, int>> getOwnedCountsBySeries(List<int> seriesIds) async {
    if (seriesIds.isEmpty) return {};
    final query = selectOnly(attachedDatabase.libraryItems)
      ..addColumns([attachedDatabase.libraryItems.metronSeriesId, countAll()])
      ..where(
        attachedDatabase.libraryItems.metronSeriesId.isIn(seriesIds) &
            attachedDatabase.libraryItems.ownershipStatus.equals("owned") &
            attachedDatabase.libraryItems.deletedAt.isNull(),
      )
      ..groupBy([attachedDatabase.libraryItems.metronSeriesId]);
    final rows = await query.get();
    final counts = <int, int>{};
    for (final row in rows) {
      final seriesId =
          row.read(attachedDatabase.libraryItems.metronSeriesId) ?? 0;
      if (seriesId > 0) {
        counts[seriesId] = row.read(countAll()) as int;
      }
    }
    return counts;
  }

  Stream<List<LibraryItem>> watchAll() {
    return (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.deletedAt.isNull())).watch();
  }

  Future<Map<String, LibraryItem>> getItemsByIds(List<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final r in rows) r.id: r};
  }

  Stream<List<LibraryItem>> watchByIssueIds(List<int> metronIssueIds) {
    if (metronIssueIds.isEmpty) {
      return const Stream.empty();
    }
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.metronIssueId.isIn(metronIssueIds) & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Stream<List<LibraryItem>> watchByIssueId(int metronIssueId) {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.metronIssueId.equals(metronIssueId) & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Future<LibraryItem?> getById(String id) => (select(
    attachedDatabase.libraryItems,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<LibraryItem> requireById(String id) async {
    final item = await getById(id);
    if (item == null) {
      throw StateError("Library item $id not found");
    }
    return item;
  }

  Future<void> applyOptimisticPatch(
    String id, {
    Value<bool>? isRead,
    Value<int?>? rating,
    Value<String>? syncStatus,
    Value<String?>? notes,
    Value<String>? format,
    Value<String?>? conditionGrade,
    Value<double?>? pricePaid,
    Value<String?>? purchaseDate,
    Value<String?>? acquiredOn,
    Value<int>? quantityOwned,
    Value<String>? ownershipStatus,
    Value<String?>? remoteModified,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (update(
      attachedDatabase.libraryItems,
    )..where((t) => t.id.equals(id))).write(
      LibraryItemsCompanion(
        isRead: isRead ?? const Value.absent(),
        rating: rating ?? const Value.absent(),
        syncStatus: syncStatus ?? const Value.absent(),
        notes: notes ?? const Value.absent(),
        format: format ?? const Value.absent(),
        conditionGrade: conditionGrade ?? const Value.absent(),
        pricePaid: pricePaid ?? const Value.absent(),
        purchaseDate: purchaseDate ?? const Value.absent(),
        acquiredOn: acquiredOn ?? const Value.absent(),
        quantityOwned: quantityOwned ?? const Value.absent(),
        ownershipStatus: ownershipStatus ?? const Value.absent(),
        remoteModified: remoteModified ?? const Value.absent(),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> applyOptimisticDelete(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (update(
      attachedDatabase.libraryItems,
    )..where((t) => t.id.equals(id))).write(
      LibraryItemsCompanion(
        deletedAt: Value(now),
        syncStatus: const Value("pending"),
        updatedAt: Value(now),
      ),
    );
  }

  /// Items removed here but not yet on Metron are treated as gone. Use
  /// [getByIssueIds] to include them.
  Future<LibraryItem?> getByIssueId(int metronIssueId) async {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.metronIssueId.equals(metronIssueId) & t.deletedAt.isNull(),
        ))
        .getSingleOrNull();
  }

  Future<void> upsert(LibraryItemsCompanion entry) async {
    await transaction(() async {
      await into(attachedDatabase.libraryItems).insertOnConflictUpdate(entry);
      if (entry.id.present) {
        await attachedDatabase.syncMetaDao.deleteByKey(
          "delete:library_items:${entry.id.value}",
        );
      }
    });
  }

  Future<void> deleteById(String id) async {
    await transaction(() async {
      await (delete(
        attachedDatabase.libraryItems,
      )..where((t) => t.id.equals(id))).go();
      await attachedDatabase.syncMetaDao.set(
        "delete:library_items:$id",
        DateTime.now().toUtc().toIso8601String(),
      );
    });
  }

  Future<void> deleteByIssueId(int metronIssueId) async {
    final item = (await getByIssueIds([metronIssueId]))[metronIssueId];
    if (item != null) {
      await deleteById(item.id);
    }
  }

  /// Removes local synced library items that were missing during a full collection scan [scanId].
  /// Preserves pending or locally modified rows.
  Future<int> reconcileMissingFromScan(String scanId) async {
    final missing =
        await (select(attachedDatabase.libraryItems)..where(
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

  Stream<List<LibraryItem>> watchCollected() {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.ownershipStatus.equals("owned") & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Stream<List<LibraryItem>> watchWishlist() {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.ownershipStatus.equals("wishlist") & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Future<List<int>> getOwnedIssueIds() async {
    final rows =
        await (select(attachedDatabase.libraryItems)..where(
              (t) => t.ownershipStatus.equals("owned") & t.deletedAt.isNull(),
            ))
            .get();
    return rows.map((r) => r.metronIssueId).toList();
  }

  Future<List<int>> getWishlistedIssueIds() async {
    final rows =
        await (select(attachedDatabase.libraryItems)..where(
              (t) =>
                  t.ownershipStatus.equals("wishlist") & t.deletedAt.isNull(),
            ))
            .get();
    return rows.map((r) => r.metronIssueId).toList();
  }

  Future<List<LibraryItem>> getBySeriesId(int metronSeriesId) async {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.metronSeriesId.equals(metronSeriesId) & t.deletedAt.isNull(),
        ))
        .get();
  }

  Future<Map<int, LibraryItem>> getByIssueIds(List<int> metronIssueIds) async {
    if (metronIssueIds.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.metronIssueId.isIn(metronIssueIds))).get();
    return {for (final r in rows) r.metronIssueId: r};
  }

  Future<void> batchUpdatePricePaid(Map<int, double> priceByIssueId) async {
    if (priceByIssueId.isEmpty) return;
    final issueIds = priceByIssueId.keys.toList();
    final existingMap = await getByIssueIds(issueIds);
    if (existingMap.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final updates = <LibraryItemsCompanion>[];
    for (final entry in priceByIssueId.entries) {
      final existing = existingMap[entry.key];
      if (existing == null || existing.pricePaid != null) continue;
      updates.add(
        LibraryItemsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          metronIssueId: Value(existing.metronIssueId),
          metronSeriesId: Value(existing.metronSeriesId),
          ownershipStatus: Value(existing.ownershipStatus),
          isRead: Value(existing.isRead),
          rating: Value(existing.rating),
          purchaseDate: Value(existing.purchaseDate),
          pricePaid: Value(entry.value),
          quantityOwned: Value(existing.quantityOwned),
          format: Value(existing.format),
          firstReadAt: Value(existing.firstReadAt),
          conditionGrade: Value(existing.conditionGrade),
          acquiredOn: Value(existing.acquiredOn),
          notes: Value(existing.notes),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(now),
        ),
      );
    }
    if (updates.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.libraryItems, updates);
    });
  }

  Stream<List<LibraryItem>> watchBySeriesId(int metronSeriesId) {
    return (select(attachedDatabase.libraryItems)..where(
          (t) => t.metronSeriesId.equals(metronSeriesId) & t.deletedAt.isNull(),
        ))
        .watch();
  }

  Future<void> batchUpsert(List<LibraryItemsCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(attachedDatabase.libraryItems, entries);
      for (final entry in entries) {
        if (!entry.id.present) continue;
        b.deleteWhere(
          attachedDatabase.syncMeta,
          (t) => t.key.equals("delete:library_items:${entry.id.value}"),
        );
      }
    });
  }

  Future<void> batchDeleteByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await transaction(() async {
      await (delete(
        attachedDatabase.libraryItems,
      )..where((t) => t.id.isIn(ids))).go();
      await batch((b) {
        b.insertAllOnConflictUpdate(attachedDatabase.syncMeta, [
          for (final id in ids)
            SyncMetaCompanion.insert(
              key: "delete:library_items:$id",
              value: now,
            ),
        ]);
      });
    });
  }

  Future<void> batchDeleteBySeriesId(int metronSeriesId) async {
    await transaction(() async {
      final items = await (select(
        attachedDatabase.libraryItems,
      )..where((t) => t.metronSeriesId.equals(metronSeriesId))).get();
      if (items.isEmpty) return;
      final ids = items.map((item) => item.id).toList();
      final now = DateTime.now().toUtc().toIso8601String();
      await (delete(
        attachedDatabase.libraryItems,
      )..where((t) => t.id.isIn(ids))).go();
      await batch((b) {
        b.insertAllOnConflictUpdate(attachedDatabase.syncMeta, [
          for (final id in ids)
            SyncMetaCompanion.insert(
              key: "delete:library_items:$id",
              value: now,
            ),
        ]);
      });
    });
  }

  Future<List<LibraryItem>> getUnsyncedItems() async {
    return (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.syncStatus.isNotValue("synced"))).get();
  }

  Stream<List<LibraryItem>> watchUnsyncedItems() {
    return (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.syncStatus.isNotValue("synced"))).watch();
  }

  Future<LibraryItem?> getByMetronCollectionId(int metronCollectionId) async {
    return (select(attachedDatabase.libraryItems)
          ..where((t) => t.metronCollectionId.equals(metronCollectionId)))
        .getSingleOrNull();
  }

  Future<Map<int, LibraryItem>> getByMetronCollectionIds(
    List<int> metronCollectionIds,
  ) async {
    if (metronCollectionIds.isEmpty) return {};
    final rows = await (select(
      attachedDatabase.libraryItems,
    )..where((t) => t.metronCollectionId.isIn(metronCollectionIds))).get();
    return {
      for (final r in rows)
        if (r.metronCollectionId != null) r.metronCollectionId!: r,
    };
  }

  Future<void> updateSyncStatus(
    String id,
    String syncStatus, {
    int? metronCollectionId,
  }) async {
    await (update(
      attachedDatabase.libraryItems,
    )..where((t) => t.id.equals(id))).write(
      LibraryItemsCompanion(
        syncStatus: Value(syncStatus),
        metronCollectionId: metronCollectionId != null
            ? Value(metronCollectionId)
            : const Value.absent(),
      ),
    );
  }

  Future<void> insertReadLog(LibraryReadLogsCompanion entry) async {
    await into(attachedDatabase.libraryReadLogs).insert(entry);
  }

  Stream<List<LibraryReadLog>> watchReadLogsByIssueId(int metronIssueId) {
    final itemId = "lib-$metronIssueId";
    return (select(
      attachedDatabase.libraryReadLogs,
    )..where((t) => t.collectionItemId.equals(itemId))).watch();
  }

  // ---------------------------------------------------------------------------
  // Aggregate Stats Methods
  // ---------------------------------------------------------------------------

  Stream<int> watchOwnedCount() {
    final col = countAll(
      filter:
          attachedDatabase.libraryItems.ownershipStatus.equals("owned") &
          attachedDatabase.libraryItems.deletedAt.isNull(),
    );
    return (selectOnly(attachedDatabase.libraryItems)..addColumns([col]))
        .watch()
        .map((rows) => rows.isNotEmpty ? (rows.first.read(col) ?? 0) : 0);
  }
}
