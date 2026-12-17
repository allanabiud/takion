import "dart:convert";

import "package:drift/drift.dart";
import "package:takion/src/data/catalog/datasources/local/paged_cache_codec.dart";
import "package:takion/src/data/catalog/dto/paged_response_dto.dart";
import "package:takion/src/data/common/drift/database.dart";

/// A stored page, and when it was fetched. [cachedAt] is null when the page
/// should be fetched again.
typedef StoredPage<T> = ({PagedResponseDto<T> page, DateTime? cachedAt});

/// Stores the pages of one kind of list.
///
/// The items go into the shared `metron_*` tables (see [PagedCacheCodec]). A
/// page itself is only its place in the list, in `paged_query_caches`, and the
/// ids on it, in `paged_query_items`. So a stored page always shows the latest
/// known details.
class PagedLocalCache<T> {
  PagedLocalCache(this._db, this.name)
    : _codec = resolvePagedCacheCodec<T>(name);

  final AppDatabase _db;
  final PagedCacheCodec<T> _codec;
  final String name;

  Future<void> store(String key, PagedResponseDto<T> page) {
    return _db.transaction(() async {
      await _codec.upsertEntities(_db, page.results);
      await _db
          .into(_db.pagedQueryCaches)
          .insertOnConflictUpdate(
            PagedQueryCachesCompanion(
              cacheKeyPrefix: Value(name),
              pageKey: Value(key),
              count: Value(page.count),
              next: Value(page.next),
              previous: Value(page.previous),
              cachedAt: Value(DateTime.now().toUtc().toIso8601String()),
            ),
          );
      await (_db.delete(_db.pagedQueryItems)..where(
            (table) =>
                table.cacheKeyPrefix.equals(name) & table.pageKey.equals(key),
          ))
          .go();
      await _db.batch((batch) {
        batch.insertAll(_db.pagedQueryItems, [
          for (final (position, item) in page.results.indexed)
            PagedQueryItemsCompanion.insert(
              cacheKeyPrefix: name,
              pageKey: key,
              position: position,
              entityId: _codec.entityId(item),
            ),
        ]);
      });
    });
  }

  /// When the page under [key] was stored, without reading its items.
  Future<DateTime?> cachedAt(String key) async {
    final row =
        await (_db.select(_db.pagedQueryCaches)..where(
              (table) =>
                  table.cacheKeyPrefix.equals(name) & table.pageKey.equals(key),
            ))
            .getSingleOrNull();
    return row == null ? null : DateTime.tryParse(row.cachedAt);
  }

  /// The stored page, or null when it is missing or not complete any more.
  Future<StoredPage<T>?> read(String key) async {
    final row =
        await (_db.select(_db.pagedQueryCaches)..where(
              (table) =>
                  table.cacheKeyPrefix.equals(name) & table.pageKey.equals(key),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    final itemRows =
        await (_db.select(_db.pagedQueryItems)
              ..where(
                (table) =>
                    table.cacheKeyPrefix.equals(name) &
                    table.pageKey.equals(key),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.position)]))
            .get();
    final items = itemRows.isEmpty
        ? <T>[]
        : await _codec.loadByIds(_db, [
            for (final item in itemRows) item.entityId,
          ]);
    if (items == null) return null;
    return (
      page: PagedResponseDto(
        count: row.count ?? items.length,
        next: row.next,
        previous: row.previous,
        results: items,
      ),
      // Weeks stored without a count can lack everything after the first page.
      cachedAt: row.count == null ? null : DateTime.tryParse(row.cachedAt),
    );
  }
}

/// Stores the details of one kind of entry as Metron sent them.
class DetailsLocalCache {
  DetailsLocalCache(this._db, this.name);

  final AppDatabase _db;
  final String name;

  static const _accountId = "local-user";
  static const _keepFor = Duration(days: 3);

  String _cacheKey(int id) => "details:$name:$id";

  Future<void> store(int id, Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return _db.remoteCacheDao.upsertEntry(
      accountId: _accountId,
      cacheKey: _cacheKey(id),
      payloadJson: jsonEncode(json),
      fetchedAt: now,
      staleAt: now.add(_keepFor),
      lastAccessedAt: now,
      isPinned: false,
    );
  }

  Future<Map<String, dynamic>?> read(int id) async {
    final entry = await _db.remoteCacheDao.getEntry(
      _accountId,
      _cacheKey(id),
      touch: true,
    );
    try {
      return switch (entry?.payloadJson) {
        final json? => jsonDecode(json) as Map<String, dynamic>,
        null => null,
      };
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> cachedAt(int id) async =>
      (await _db.remoteCacheDao.getEntry(_accountId, _cacheKey(id)))?.fetchedAt;
}
