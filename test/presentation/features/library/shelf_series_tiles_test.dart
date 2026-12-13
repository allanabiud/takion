import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_theme.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/presentation/features/library/my_comics_screen.dart";
import "package:takion/src/presentation/features/library/read_screen.dart";
import "package:takion/src/presentation/features/library/unrated_screen.dart";
import "package:takion/src/presentation/features/library/unread_screen.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  late AppDatabase db;

  /// A series of 40 comics: 5 owned, of which 2 are read and 1 is rated, and
  /// 1 that was read but is not owned. Another one has an unknown length.
  Future<void> seed() async {
    for (final (id, name, total) in [(1, "Saga", 40), (2, "Vision", null)]) {
      await db
          .into(db.metronSeries)
          .insert(
            MetronSeriesCompanion.insert(
              id: Value(id),
              name: name,
              issueCount: Value(total),
            ),
          );
      for (final (index, (ownership, isRead, rating)) in [
        ("owned", true, 4),
        ("owned", true, null),
        ("owned", false, null),
        ("owned", false, null),
        ("owned", false, null),
        ("not_owned", true, null),
      ].indexed) {
        await db
            .into(db.libraryItems)
            .insert(
              LibraryItemsCompanion.insert(
                id: "lib-$id-$index",
                userId: "local-user",
                metronIssueId: id * 100 + index,
                metronSeriesId: id,
                ownershipStatus: ownership,
                isRead: isRead,
                rating: Value(rating),
                format: "print",
                createdAt: "2026-01-01T00:00:00.000Z",
                updatedAt: "2026-01-01T00:00:00.000Z",
              ),
            );
      }
    }
  }

  for (final (name, screen, texts) in [
    ("my_comics", const MyComicsScreen(), ["5/40", "5 owned"]),
    ("read", const ReadScreen(), ["3/6", "3/6"]),
    ("unread", const UnreadScreen(), ["3 unread", "3 unread"]),
    ("unrated", const UnratedScreen(), ["2 unrated", "2 unrated"]),
  ]) {
    testWidgets("$name says how many of the user's comics it is about", (
      tester,
    ) async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(seed);
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            driftDatabaseProvider.overrideWithValue(db),
            seriesCoverImageProvider.overrideWith(
              (ref, id) => Stream.value(null),
            ),
            cachedSeriesIssueCountProvider.overrideWith(
              (ref, id) => Stream.value(null),
            ),
          ],
          child: MaterialApp(theme: AppThemes.dark(), home: screen),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 150));
      }

      for (final text in texts.toSet()) {
        expect(
          find.text(text, findRichText: true),
          findsNWidgets(texts.where((other) => other == text).length),
        );
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 6));
      await tester.runAsync(db.close);
    });
  }
}
