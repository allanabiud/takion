import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

class SyncConflictDao extends DatabaseAccessor<AppDatabase> {
  SyncConflictDao(super.db);

  Future<void> upsert(SyncConflictsCompanion conflict) =>
      into(attachedDatabase.syncConflicts).insertOnConflictUpdate(conflict);

  Future<void> resolve(String id, String resolution) =>
      (update(
        attachedDatabase.syncConflicts,
      )..where((t) => t.id.equals(id))).write(
        SyncConflictsCompanion(
          state: const Value("resolved"),
          resolution: Value(resolution),
          resolvedAt: Value(DateTime.now().toUtc()),
        ),
      );
}
