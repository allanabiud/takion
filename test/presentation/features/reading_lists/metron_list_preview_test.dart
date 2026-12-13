import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _MockRepository extends Mock implements CatalogRepository {}

void main() {
  late AppDatabase db;
  late _MockRepository repository;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = _MockRepository();
    container = ProviderContainer(
      overrides: [
        driftDatabaseProvider.overrideWithValue(db),
        metronRepositoryProvider.overrideWithValue(repository),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test("the first comics of a list are fetched once and shown live", () async {
    when(() => repository.fetchReadingListPreview(7)).thenAnswer((_) async {
      await db
          .into(db.metronSeries)
          .insert(
            MetronSeriesCompanion.insert(id: const Value(1), name: "Storm"),
          );
      await db
          .into(db.metronIssues)
          .insert(
            MetronIssuesCompanion.insert(
              id: const Value(11),
              number: "3",
              seriesId: const Value(1),
            ),
          );
      await db.junctionDao.replaceMetronReadingListItems(7, [
        for (var i = 0; i < 5; i++)
          MetronReadingListItemsCompanion.insert(
            listId: 7,
            targetId: 11 + i,
            order: Value(i),
          ),
      ]);
    });

    final subscription = container.listen(
      metronListPreviewProvider(7),
      (_, _) {},
    );
    for (var i = 0; i < 100; i++) {
      if (subscription.read().value?.isNotEmpty ?? false) break;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    final items = subscription.read().value!;
    expect(items.map((item) => item.targetId), [
      "issue-11",
      "issue-12",
      "issue-13",
    ]);
    expect(items.first.seriesName, "Storm");
    expect(items.first.issueNumber, "3");
    verify(() => repository.fetchReadingListPreview(7)).called(1);
  });

  test("a stored list is not fetched again", () async {
    await db.junctionDao.replaceMetronReadingListItems(7, [
      MetronReadingListItemsCompanion.insert(listId: 7, targetId: 11),
    ]);
    final subscription = container.listen(
      metronListPreviewProvider(7),
      (_, _) {},
    );
    await container.read(metronListPreviewProvider(7).future);
    expect(subscription.read().value, hasLength(1));
    verifyNever(() => repository.fetchReadingListPreview(any()));
  });
}
