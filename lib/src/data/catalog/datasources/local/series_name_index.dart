import "package:takion/src/data/common/drift/database.dart" as db;

class SeriesNameIndex {
  SeriesNameIndex(this._database);

  final db.AppDatabase _database;

  Future<void> add(String name) async {
    final normalized = _normalize(name);
    if (normalized.isEmpty) return;
    await _database.seriesNameDao.add(normalized, name);
  }

  Future<void> addAll(Iterable<String> names) async {
    final entries = names
        .map((n) {
          final normalized = _normalize(n);
          if (normalized.isEmpty) return null;
          return (normalized: normalized, original: n);
        })
        .nonNulls
        .toList();
    if (entries.isEmpty) return;
    await _database.seriesNameDao.addAll(entries);
  }

  String _cleanQuery(String query) {
    return query.trim().toLowerCase().replaceAll(RegExp(r"[^\w\s]"), "");
  }

  String _normalize(String name) {
    return _cleanQuery(name).replaceAll(RegExp(r"\s+"), "");
  }
}
