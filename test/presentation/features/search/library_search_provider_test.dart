import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/commands/collection_command_service.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/presentation/features/search/providers/library_search_provider.dart";
import "package:takion/src/presentation/providers/providers.dart"
    show driftDatabaseProvider;

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    );
    for (final (id, name) in [
      (1, "Storm"),
      (2, "100% Wolverine"),
      (3, "Saga"),
    ]) {
      await db
          .into(db.metronSeries)
          .insert(MetronSeriesCompanion.insert(id: Value(id), name: name));
      await db
          .into(db.metronIssues)
          .insert(
            MetronIssuesCompanion.insert(
              id: Value(id * 100 + 12),
              seriesId: Value(id),
              number: "12",
            ),
          );
    }
    final collection = CollectionCommandService(db);
    await collection.addToCollection(issueId: 112, seriesId: 1);
    await collection.addToCollection(issueId: 212, seriesId: 2);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<List<String>> series(String query) async => [
    for (final match in await container.read(
      librarySeriesSearchProvider(query).future,
    ))
      match.series.name,
  ];
  Future<List<int?>> issues(String query) async => [
    for (final issue in await container.read(
      libraryIssueSearchProvider(query).future,
    ))
      issue.id,
  ];

  test("finds only series the user has", () async {
    expect(await series("sto"), ["Storm"]);
    expect(await series("saga"), isEmpty);
    expect(await series("  "), isEmpty);
  });

  test("treats wildcard characters as text", () async {
    expect(await series("%"), ["100% Wolverine"]);
    expect(await series("_"), isEmpty);
  });

  test("finds an issue by series and number, with or without #", () async {
    expect(await issues("storm 12"), [112]);
    expect(await issues("storm #12"), [112]);
    expect(await issues("storm 13"), isEmpty);
  });
}
