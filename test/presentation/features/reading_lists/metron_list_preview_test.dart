import "dart:async";

import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_wall.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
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

  Future<void> store(int id, {String? cover}) => db
      .into(db.metronIssues)
      .insertOnConflictUpdate(
        MetronIssuesCompanion.insert(
          id: Value(id),
          number: "$id",
          seriesId: const Value(1),
          imageUrl: Value(cover),
        ),
      );

  Future<void> storeList() => db.junctionDao.replaceMetronReadingListItems(7, [
    for (var i = 0; i < 5; i++)
      MetronReadingListItemsCompanion.insert(
        listId: 7,
        targetId: 11 + i,
        order: Value(i),
      ),
  ]);

  test("the first comics are known once the list was opened", () async {
    await db
        .into(db.metronSeries)
        .insert(
          MetronSeriesCompanion.insert(id: const Value(1), name: "Storm"),
        );
    await store(11);
    final subscription = container.listen(
      metronListPreviewProvider(7),
      (_, _) {},
    );
    await container.read(metronListPreviewProvider(7).future);
    expect(subscription.read().value, isEmpty);

    await storeList();
    await pumpEventQueue();
    final items = subscription.read().value!;
    expect(items.map((item) => item.targetId), [
      "issue-11",
      "issue-12",
      "issue-13",
    ]);
    expect(items.first.seriesName, "Storm");
    verifyZeroInteractions(repository);
  });

  testWidgets("a list being browsed shows its covers when all are stored", (
    tester,
  ) async {
    final covers = <int, StreamController<String?>>{
      for (final id in [11, 12, 13]) id: StreamController(),
    };
    final now = DateTime(2026);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metronRepositoryProvider.overrideWithValue(repository),
          metronListPreviewProvider.overrideWith(
            (ref, id) => Stream.value([
              for (final id in covers.keys)
                LocalReadingListItem(
                  targetId: "issue-$id",
                  isSeries: false,
                  role: ItemRole.standard,
                  isRead: false,
                  seriesId: 1,
                ),
            ]),
          ),
          storedIssueCoverProvider.overrideWith(
            (ref, id) => covers[id]!.stream,
          ),
          readingListProgressProvider.overrideWith(
            (ref, list) => (readCount: 0, totalCount: 3),
          ),
          isReadingListFavoriteProvider.overrideWith(
            (ref, id) => Stream.value(false),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ReadingListCard(
              isMetronBrowse: true,
              onTap: () {},
              list: LocalReadingList(
                id: "metron-7",
                title: "Storm",
                description: "",
                isOrdered: true,
                contentType: ListContentType.issue,
                createdAt: now,
                updatedAt: now,
                items: const [],
                metronSourceId: 7,
              ),
            ),
          ),
        ),
      ),
    );

    covers[11]!.add("https://example.com/1.jpg");
    covers[12]!.add("https://example.com/2.jpg");
    covers[13]!.add(null);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    Finder wall(int covers) => find.byWidgetPredicate(
      (widget) => widget is ReadingListWall && widget.covers.length == covers,
    );
    expect(wall(0), findsOneWidget);

    covers[13]!.add("https://example.com/3.jpg");
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(wall(3), findsOneWidget);
    verifyZeroInteractions(repository);
  });
}
