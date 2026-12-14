import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class RemoteCacheDao extends DatabaseAccessor<AppDatabase> {
  RemoteCacheDao(super.db);

  Future<RemoteCacheEntry?> get(String accountId, String cacheKey) =>
      (select(attachedDatabase.remoteCacheEntries)..where(
            (t) => t.accountId.equals(accountId) & t.cacheKey.equals(cacheKey),
          ))
          .getSingleOrNull();

  Future<RemoteCacheEntry?> getEntry(
    String accountId,
    String cacheKey, {
    bool touch = false,
  }) async {
    final entry = await get(accountId, cacheKey);
    if (entry != null && touch) {
      await touchEntry(accountId, cacheKey);
    }
    return entry;
  }

  Future<void> upsert(RemoteCacheEntriesCompanion entry) =>
      into(attachedDatabase.remoteCacheEntries).insertOnConflictUpdate(entry);

  Future<void> upsertEntry({
    required String accountId,
    required String cacheKey,
    String? etag,
    String? lastModified,
    String? payloadJson,
    required DateTime fetchedAt,
    required DateTime staleAt,
    DateTime? lastAccessedAt,
    bool isPinned = false,
  }) {
    final accessed = lastAccessedAt ?? DateTime.now().toUtc();
    return upsert(
      RemoteCacheEntriesCompanion(
        accountId: Value(accountId),
        cacheKey: Value(cacheKey),
        etag: Value(etag),
        lastModified: Value(lastModified),
        payloadJson: Value(payloadJson),
        fetchedAt: Value(fetchedAt),
        staleAt: Value(staleAt),
        lastAccessedAt: Value(accessed),
        isPinned: Value(isPinned),
      ),
    );
  }

  Future<void> touchEntry(
    String accountId,
    String cacheKey, {
    DateTime? fetchedAt,
    DateTime? staleAt,
    DateTime? accessedAt,
  }) async {
    final now = accessedAt ?? DateTime.now().toUtc();
    final companion = RemoteCacheEntriesCompanion(
      lastAccessedAt: Value(now),
      fetchedAt: fetchedAt != null ? Value(fetchedAt) : const Value.absent(),
      staleAt: staleAt != null ? Value(staleAt) : const Value.absent(),
    );
    await (update(attachedDatabase.remoteCacheEntries)..where(
          (t) => t.accountId.equals(accountId) & t.cacheKey.equals(cacheKey),
        ))
        .write(companion);
  }

  Future<int> clearAll(String accountId, {bool includePinned = false}) =>
      (delete(attachedDatabase.remoteCacheEntries)..where(
            (t) =>
                t.accountId.equals(accountId) &
                (includePinned
                    ? const Constant(true)
                    : t.isPinned.equals(false)),
          ))
          .go();
}
