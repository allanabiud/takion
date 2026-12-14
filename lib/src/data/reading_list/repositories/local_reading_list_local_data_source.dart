import "dart:convert";

import "package:drift/drift.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/data/common/drift/database.dart" as db;
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/core/logging/app_logger.dart";

final localReadingListLocalDataSourceProvider =
    Provider<LocalReadingListRepository>((ref) {
      return LocalReadingListLocalDataSource(ref.read(driftDatabaseProvider));
    });

class LocalReadingListLocalDataSource implements LocalReadingListRepository {
  final db.AppDatabase _database;

  LocalReadingListLocalDataSource(this._database);

  /// The items of a list are kept as one JSON value. If that cannot be read,
  /// the plain rows still say which comics were in it.
  Future<LocalReadingList> _toDomain(db.ReadingList d) async {
    List<LocalReadingListItem> items;
    try {
      items = [
        for (final entry in (jsonDecode(d.itemsJson) as List).whereType<Map>())
          LocalReadingListItem.fromJson(Map<String, dynamic>.from(entry)),
      ];
    } catch (e) {
      AppLogger.warning("Failed to decode reading list items", error: e);
      items = [
        for (final row in await _database.readingListDao.getItems(d.id))
          LocalReadingListItem(
            targetId: row.targetId,
            isSeries: row.isSeries,
            role: ItemRole.values.asNameMap()[row.role] ?? ItemRole.standard,
            isRead: row.isRead,
          ),
      ];
    }

    final updatedAt = DateTime.tryParse(d.updatedAt) ?? DateTime.now();
    return LocalReadingList(
      id: d.id,
      title: d.title,
      description: d.description,
      isOrdered: d.isOrdered,
      contentType:
          ListContentType.values.asNameMap()[d.contentType] ??
          ListContentType.issue,
      createdAt: DateTime.tryParse(d.createdAt) ?? updatedAt,
      updatedAt: updatedAt,
      items: _withoutDuplicates(items),
      metronSourceId: d.metronSourceId,
      metronArcId: d.metronArcId,
      metronAttributionSource: d.metronAttributionSource,
      metronAttributionUrl: d.metronAttributionUrl,
      metronImageUrl: d.metronImageUrl,
      metronListType: d.metronListType,
      lastSyncedAt: DateTime.tryParse(d.lastSyncedAt ?? ""),
    );
  }

  /// A comic is in a list once. The first place it was given counts.
  static List<LocalReadingListItem> _withoutDuplicates(
    Iterable<LocalReadingListItem> items,
  ) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (item.targetId.isNotEmpty && seen.add(item.targetId)) item,
    ];
  }

  /// Keeps the names of comics with the list, so that it can be shown and
  /// shared without asking Metron for them.
  Future<List<LocalReadingListItem>> _withNames(
    List<LocalReadingListItem> items,
  ) async {
    bool isNameless(LocalReadingListItem item) =>
        item.seriesName?.trim().isEmpty ?? true;
    final nameless = items.where(isNameless).toList();
    if (nameless.isEmpty) return items;

    int idOf(LocalReadingListItem item) =>
        int.tryParse(item.targetId.split("-").last) ?? 0;
    final dao = _database.metronEntityDao;
    final issues = await dao.getIssuesByIds([
      for (final item in nameless)
        if (!item.isSeries) idOf(item),
    ]);
    final series = await dao.getSeriesByIds([
      for (final item in nameless)
        if (item.isSeries) idOf(item),
      for (final issue in issues.values) ?issue.seriesId,
    ]);
    return [
      for (final item in items)
        if (!isNameless(item))
          item
        else if (issues[item.isSeries ? 0 : idOf(item)] case final issue?)
          item.copyWith(
            seriesId: issue.seriesId,
            seriesName: series[issue.seriesId]?.name,
            seriesVolume: series[issue.seriesId]?.volume,
            yearBegan: series[issue.seriesId]?.yearBegan,
            issueNumber: issue.number,
            storeDate: DateTime.tryParse(issue.storeDate ?? ""),
            coverDate: DateTime.tryParse(issue.coverDate ?? ""),
          )
        else if (series[item.isSeries ? idOf(item) : 0] case final found?)
          item.copyWith(
            seriesName: found.name,
            seriesVolume: found.volume,
            yearBegan: found.yearBegan,
          )
        else
          item,
    ];
  }

  static String _utc(DateTime time) => time.toUtc().toIso8601String();

  @override
  Future<void> createList(LocalReadingList list) {
    return _database.transaction(() async {
      final items = await _withNames(_withoutDuplicates(list.items));
      await _database.readingListDao.upsertList(
        db.ReadingListsCompanion(
          id: Value(list.id),
          title: Value(list.title),
          description: Value(list.description),
          isOrdered: Value(list.isOrdered),
          contentType: Value(list.contentType.name),
          itemsJson: Value(jsonEncode([for (final i in items) i.toJson()])),
          metronSourceId: Value(list.metronSourceId),
          metronArcId: Value(list.metronArcId),
          metronAttributionSource: Value(list.metronAttributionSource),
          metronAttributionUrl: Value(list.metronAttributionUrl),
          metronImageUrl: Value(list.metronImageUrl),
          metronListType: Value(list.metronListType),
          lastSyncedAt: Value(switch (list.lastSyncedAt) {
            final time? => _utc(time),
            null => null,
          }),
          createdAt: Value(_utc(list.createdAt)),
          updatedAt: Value(_utc(list.updatedAt)),
        ),
      );
      await _database.readingListDao.replaceItems(list.id, [
        for (final (index, item) in items.indexed)
          db.ReadingListItemsCompanion(
            id: Value("${list.id}:${item.targetId}"),
            listId: Value(list.id),
            targetId: Value(item.targetId),
            isSeries: Value(item.isSeries),
            role: Value(item.role.name),
            isRead: Value(item.isRead),
            sortOrder: Value(index),
          ),
      ]);
    });
  }

  @override
  Future<void> updateList(LocalReadingList list) =>
      createList(list.copyWith(updatedAt: DateTime.now()));

  @override
  Future<void> markSynced(String listId, DateTime time) =>
      _database.readingListDao.setLastSyncedAt(listId, _utc(time));

  @override
  Future<void> deleteList(String id) => _database.readingListDao.deleteById(id);

  @override
  Stream<List<LocalReadingList>> watchAllLists() => _database.readingListDao
      .watchAll()
      .asyncMap((rows) async => [for (final row in rows) await _toDomain(row)]);

  @override
  Future<List<LocalReadingList>> getAllLists() => watchAllLists().first;

  @override
  Future<LocalReadingList?> getListById(String id) async {
    final d = await _database.readingListDao.getById(id);
    return d == null ? null : _toDomain(d);
  }

  @override
  Future<int> addItemsToList(String listId, List<LocalReadingListItem> items) {
    return _database.transaction(() async {
      final list = await getListById(listId);
      if (list == null) throw StateError("The reading list is gone");
      final all = _withoutDuplicates([...list.items, ...items]);
      final count = all.length - list.items.length;
      if (count > 0) await updateList(list.copyWith(items: all));
      return count;
    });
  }

  @override
  Future<LocalReadingList?> findByMetronSourceId(int metronSourceId) async {
    final d = await _database.readingListDao.getByMetronId(
      sourceId: metronSourceId,
    );
    return d == null ? null : _toDomain(d);
  }

  @override
  Future<LocalReadingList?> findByMetronArcId(int metronArcId) async {
    final d = await _database.readingListDao.getByMetronId(arcId: metronArcId);
    return d == null ? null : _toDomain(d);
  }
}
