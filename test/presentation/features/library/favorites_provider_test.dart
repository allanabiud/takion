import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/catalog/entities/character_details.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _Catalog extends Mock implements CatalogRepository {}

void main() {
  test("only favorites that were never stored are requested", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final catalog = _Catalog();
    final container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        metronRepositoryProvider.overrideWithValue(catalog),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    when(() => catalog.getCharacterDetails(any())).thenAnswer(
      (call) async => CharacterDetails(
        id: call.positionalArguments.single as int,
        name: "From Metron",
        slug: "from-metron",
      ),
    );

    await db
        .into(db.metronCharacters)
        .insert(
          MetronCharactersCompanion.insert(id: const Value(1), name: "Stored"),
        );
    final favorites = container.read(favoritesRepositoryProvider);
    await favorites.toggleCharacterFavorite(1);
    await favorites.toggleCharacterFavorite(2);

    container.listen(favoriteCharactersFullListProvider, (_, _) {});
    final characters = await container.read(
      favoriteCharactersFullListProvider.future,
    );

    expect(characters.map((c) => c.name).toSet(), {"Stored", "From Metron"});
    verify(() => catalog.getCharacterDetails(2)).called(1);
    verifyNever(() => catalog.getCharacterDetails(1));
  });
}
