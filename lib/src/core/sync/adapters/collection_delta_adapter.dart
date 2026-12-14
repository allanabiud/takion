import "package:drift/drift.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/sync/adapters/remote_sync_adapter.dart";
import "package:takion/src/data/collection/datasources/remote/metron_collection_remote_data_source.dart";
import "package:takion/src/data/collection/dto/collection_item_dto.dart";
import "package:takion/src/data/common/drift/daos/library_item_dao.dart";
import "package:takion/src/data/common/drift/daos/sync_cursor_dao.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:uuid/uuid.dart";

class CollectionDeltaAdapter implements RemoteSyncAdapter {
  CollectionDeltaAdapter({
    required AppDatabase db,
    required MetronCollectionRemoteDataSource remoteDataSource,
    required LibraryItemDao libraryItemDao,
    required SyncCursorDao cursorDao,
    this.overlap = const Duration(minutes: 3),
  }) : _db = db,
       _remoteDataSource = remoteDataSource,
       _libraryItemDao = libraryItemDao,
       _cursorDao = cursorDao;

  @override
  String get resource => "collection";

  final AppDatabase _db;
  final MetronCollectionRemoteDataSource _remoteDataSource;
  final LibraryItemDao _libraryItemDao;
  final SyncCursorDao _cursorDao;
  final Duration overlap;
  static const _uuid = Uuid();
  static const _fullScanKey = "isFullScan";
  static const _countCheckedAtKey = "countCheckedAt";
  static const _countGapKey = "countGap";
  static const _countCheckInterval = Duration(days: 1);

  /// Marks that a full scan has stored the dates comics were read. Versions
  /// up to 2.2.2 dropped them, so each account is scanned once more.
  static const _readDatesKey = "readDates";
  static const _readDatesScanning = "scanning";
  static const _readDatesStored = "stored";

  @override
  Future<SyncAdapterResult> sync({
    required String accountId,
    required SyncBudget budget,
    bool forceFullSync = false,
    void Function(int count)? onProgress,
  }) async {
    final now = DateTime.now().toUtc();
    var cursor = await _cursorDao.loadCursor(accountId, resource);

    // If an in-progress scan exists with a valid nextUrl, resume from it.
    // Otherwise start fresh.
    // A forced full sync cannot continue a partial one, which has only
    // looked at recent changes.
    final bool wasFullScan =
        cursor.extra[_fullScanKey] as bool? ?? cursor.watermark == null;
    final bool isResuming =
        cursor.canResume(now) && (wasFullScan || !forceFullSync);
    final String scanId = isResuming ? cursor.scanId! : _uuid.v4();
    final DateTime scanStartedAt = isResuming
        ? (cursor.scanStartedAt ?? now)
        : now;

    // Full sync is triggered when forceFullSync is true, or if we have never synced (no watermark).
    final bool isFullSync = isResuming
        ? wasFullScan
        : forceFullSync ||
              cursor.watermark == null ||
              cursor.extra[_readDatesKey] != _readDatesStored;
    final bool startsReadDateScan =
        isFullSync &&
        !isResuming &&
        cursor.extra[_readDatesKey] != _readDatesStored;

    DateTime? queryModifiedAfter;
    if (!isFullSync && cursor.watermark != null) {
      queryModifiedAfter = cursor.watermark!.subtract(overlap);
    }

    Uri? nextUrl = isResuming ? cursor.nextUrl : null;
    var totalFetched = 0;
    var totalUpdated = 0;

    AppLogger.info(
      "Starting Collection sync (resuming: $isResuming, full: $isFullSync, nextUrl: $nextUrl, watermark: ${cursor.watermark})",
    );

    try {
      while (budget.canMakeAnotherRequest) {
        budget.recordRequest();

        final page = await _remoteDataSource.getCollectionPage(
          pageUrl: nextUrl,
          modifiedGt: nextUrl == null ? queryModifiedAfter : null,
        );

        totalFetched += page.items.length;

        await _db.transaction(() async {
          final updatedInPage = await _ingestItems(
            page.items,
            scanId: scanId,
            accountId: accountId,
          );
          totalUpdated += updatedInPage;
          onProgress?.call(totalUpdated);

          // Checkpoint cursor after every page
          cursor = cursor.copyWith(
            scanId: scanId,
            scanStartedAt: scanStartedAt,
            nextUrl: page.next,
            clearNextUrl: page.next == null,
            extra: {
              ...cursor.extra,
              _fullScanKey: isFullSync,
              if (startsReadDateScan) _readDatesKey: _readDatesScanning,
            },
          );

          await _cursorDao.saveCursor(
            accountId: accountId,
            resource: resource,
            cursor: cursor,
            isComplete: page.next == null,
          );
        });

        nextUrl = page.next;
        if (nextUrl == null) break;
      }

      final isComplete = nextUrl == null;
      var needsFullSync = false;

      if (isComplete) {
        final itemsOnMetron =
            isFullSync || _isCountCheckDue(cursor.extra, now: now)
            ? await _fetchItemCount(budget)
            : null;

        // An empty answer is also what a failed lookup looks like, so only
        // clear the library if Metron confirms that there is nothing there.
        if (isFullSync &&
            !isResuming &&
            totalFetched == 0 &&
            itemsOnMetron != 0 &&
            await _libraryItemDao.countItemsOnMetron() > 0) {
          throw StateError("Metron returned no collection items");
        }

        // Complete scan: if this was a full scan, reconcile any items deleted on remote
        if (isFullSync) {
          final removed = await _libraryItemDao.reconcileMissingFromScan(
            scanId,
          );
          AppLogger.info(
            "Collection full sync reconciled deletions: $removed items removed",
          );
        }

        final extra = {...cursor.extra}..remove(_fullScanKey);
        if (isFullSync && extra[_readDatesKey] == _readDatesScanning) {
          extra[_readDatesKey] = _readDatesStored;
        }
        if (itemsOnMetron != null) {
          final gap =
              itemsOnMetron - await _libraryItemDao.countItemsOnMetron();
          // Counts can differ for good, such as when Metron holds the same
          // issue twice. A full scan settles what is normal.
          needsFullSync = !isFullSync && gap != (extra[_countGapKey] ?? 0);
          extra[_countCheckedAtKey] = now.toIso8601String();
          if (isFullSync) extra[_countGapKey] = gap;
        }

        // Set completed watermark to scanStartedAt
        cursor = cursor.copyWith(
          watermark: scanStartedAt,
          clearNextUrl: true,
          clearScanId: true,
          clearScanStartedAt: true,
          extra: extra,
        );

        await _cursorDao.saveCursor(
          accountId: accountId,
          resource: resource,
          cursor: cursor,
          isComplete: true,
        );
      }

      if (needsFullSync) {
        AppLogger.info("Collection count differs from Metron, checking it all");
        return await sync(
          accountId: accountId,
          budget: budget,
          forceFullSync: true,
          onProgress: onProgress,
        );
      }

      return SyncAdapterResult(
        resource: resource,
        itemsFetched: totalFetched,
        itemsUpdated: totalUpdated,
        isSuccess: true,
        isComplete: isComplete,
      );
    } catch (e, st) {
      AppLogger.error("Collection sync error: $e", error: e, stackTrace: st);
      return SyncAdapterResult(
        resource: resource,
        itemsFetched: totalFetched,
        itemsUpdated: totalUpdated,
        isSuccess: false,
        isComplete: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Asking for recent changes never reveals items deleted on Metron, so once
  /// a day the number of items is compared as well.
  bool _isCountCheckDue(Map<String, dynamic> extra, {required DateTime now}) {
    final checkedAt = DateTime.tryParse(
      extra[_countCheckedAtKey] as String? ?? "",
    );
    return checkedAt == null ||
        now.difference(checkedAt).abs() >= _countCheckInterval;
  }

  Future<int?> _fetchItemCount(SyncBudget budget) async {
    if (!budget.canMakeAnotherRequest) return null;
    budget.recordRequest();
    try {
      return (await _remoteDataSource.getCollectionStats()).totalItems;
    } catch (e) {
      AppLogger.warning("Could not check the collection count", error: e);
      return null;
    }
  }

  Future<int> _ingestItems(
    List<CollectionItemDto> items, {
    required String scanId,
    required String accountId,
  }) async {
    if (items.isEmpty) return 0;

    await _db.metronEntityDao.addMissingSeries([
      for (final item in items)
        (
          id: item.seriesId,
          name: item.seriesName,
          volume: item.seriesVolume,
          yearBegan: item.seriesYearBegan,
        ),
    ]);
    await _db.metronEntityDao.addMissingIssues([
      for (final item in items)
        (
          id: item.issueId,
          seriesId: item.seriesId,
          number: item.issueNumber,
          coverDate: item.coverDate,
          storeDate: item.storeDate,
          imageUrl: null,
        ),
    ]);

    final issueIds = items.map((i) => i.issueId).where((id) => id > 0).toList();
    final existingLocal = await _libraryItemDao.getByIssueIds(issueIds);

    final companions = <LibraryItemsCompanion>[];
    final reads = <String, List<({int id, String readAt})>>{};
    final nowIso = DateTime.now().toUtc().toIso8601String();

    for (final item in items) {
      final existing = existingLocal[item.issueId];

      // If existing item has unsaved local changes pending offline sync, preserve local changes
      if (existing != null && existing.syncStatus != "synced") {
        continue;
      }

      final itemId = existing?.id ?? "lib-${item.issueId}";
      final remoteModIso = item.modified ?? nowIso;
      reads[itemId] = [
        for (final read in item.readDates)
          if (DateTime.tryParse(read.readDate) != null)
            (id: read.id, readAt: read.readDate),
      ];

      companions.add(
        LibraryItemsCompanion(
          id: Value(itemId),
          userId: Value(accountId),
          metronIssueId: Value(item.issueId),
          metronSeriesId: Value(item.seriesId),
          // Reading an issue adds it to the Metron collection, so an item
          // the user only read here is not evidence that they own it.
          ownershipStatus: Value(
            existing != null && existing.metronCollectionId == item.id
                ? existing.ownershipStatus
                : "owned",
          ),
          isRead: Value(item.isRead),
          metronCollectionId: Value(item.id),
          syncStatus: const Value("synced"),
          rating: Value(item.rating),
          // Metron does not accept changes to these once an item was added,
          // so what was chosen on this device wins over the old value there.
          purchaseDate: Value(existing?.purchaseDate ?? item.purchaseDate),
          pricePaid: Value(item.purchasePrice ?? existing?.pricePaid),
          quantityOwned: Value(
            existing != null && existing.quantityOwned > 1
                ? existing.quantityOwned
                : item.quantity,
          ),
          format: Value(
            existing != null && existing.format != "print"
                ? existing.format
                : item.bookFormat.toLowerCase(),
          ),
          firstReadAt: Value(
            existing?.firstReadAt ??
                (item.isRead ? _earliest(reads[itemId]!) : null),
          ),
          conditionGrade: Value(
            existing?.conditionGrade ?? item.grade?.toString(),
          ),
          acquiredOn: Value(existing?.acquiredOn),
          notes: Value(item.notes ?? existing?.notes),
          createdAt: Value(existing?.createdAt ?? remoteModIso),
          updatedAt: Value(remoteModIso),
          remoteModified: Value(remoteModIso),
          lastSeenScanId: Value(scanId),
          deletedAt: const Value(null),
        ),
      );
    }

    if (companions.isNotEmpty) {
      await _libraryItemDao.batchUpsert(companions);
      await _db.readLogDao.reconcileMetronReads(reads, userId: accountId);
    }

    return companions.length;
  }

  static String? _earliest(List<({int id, String readAt})> reads) {
    if (reads.isEmpty) return null;
    return reads
        .map((read) => read.readAt)
        .reduce(
          (a, b) => DateTime.parse(b).isBefore(DateTime.parse(a)) ? b : a,
        );
  }
}
