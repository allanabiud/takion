import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/catalog/datasources/local/paged_local_cache.dart";
import "package:takion/src/data/common/drift/database.dart";

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test("details are stored as Metron sent them", () async {
    final cache = DetailsLocalCache(db, "issue_details");
    expect(await cache.read(456), isNull);
    expect(await cache.cachedAt(456), isNull);

    await cache.store(456, {"id": 456, "number": "1"});

    expect(await cache.read(456), {"id": 456, "number": "1"});
    expect(await cache.cachedAt(456), isNotNull);
  });
}
