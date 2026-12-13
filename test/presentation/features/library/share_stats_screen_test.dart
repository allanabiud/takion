import "dart:io";
import "dart:ui" as ui;

import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_theme.dart";
import "package:takion/src/domain/collection/entities/collection_analytics.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/share_stats_screen.dart";
import "package:takion/src/presentation/features/library/widgets/stats_share_cards.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";

ReadingPeriodStats _reading({int reads = 42}) => ReadingPeriodStats(
  reads: reads,
  previousReads: null,
  activeDays: reads == 0 ? 0 : 14,
  previousActiveDays: null,
  bestStreak: reads == 0 ? 0 : 9,
  currentStreak: 0,
  longestStreak: 9,
  seriesRead: 11,
  rereads: 0,
  ratings: reads == 0 ? const {} : const {5: 3, 4: 2},
  readsPerDay: reads == 0 ? const {} : {DateTime(2026, 12, 3): reads},
  rankings: reads == 0
      ? const PeriodRankings()
      : const PeriodRankings(
          series: [RankedEntity(id: 1, name: "Absolute Batman", count: 9)],
        ),
  recent: const [],
);

const _collection = CollectionPeriodStats(
  added: 0,
  previousAdded: null,
  value: 0,
  previousValue: null,
  newSeries: 0,
  pulls: 0,
  addedPerDay: {},
  rankings: PeriodRankings(),
);

void main() {
  test("the period is named as people would say it", () {
    final day = DateTime(2026, 12, 13);
    String label(LibraryFilter filter) => sharePeriodLabel(filter, day);
    expect(label(LibraryFilter.week), "December 7–13");
    expect(label(LibraryFilter.month), "December 2026");
    expect(label(LibraryFilter.year), "2026");
    expect(
      sharePeriodLabel(LibraryFilter.week, DateTime(2026, 12, 2)),
      "Nov 30 – Dec 6",
    );
  });

  test("only stats with something to show have a picture", () {
    List<String> ids(ReadingPeriodStats reading, CollectionStats? totals) => [
      for (final card in buildStatsShareCards(
        filter: LibraryFilter.month,
        reading: reading,
        collection: _collection,
        totals: totals,
        now: DateTime(2026, 12, 13),
      ))
        card.id,
    ];
    expect(ids(_reading(reads: 0), null), isEmpty);
    expect(ids(_reading(), null), [
      "summary",
      "read",
      "series",
      "streak",
      "ratings",
    ]);
  });

  testWidgets("the chosen stats are shared as pictures of a screen's size", (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync("takion_share");
    addTearDown(() => folder.deleteSync(recursive: true));
    final messenger = tester.binding.defaultBinaryMessenger;
    final shared = <List<Object?>>[];
    messenger.setMockMethodCallHandler(
      const MethodChannel("plugins.flutter.io/path_provider"),
      (_) async => folder.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel("dev.fluttercommunity.plus/share"),
      (call) async {
        shared.add((call.arguments as Map)["paths"] as List<Object?>);
        return "";
      },
    );
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readingPeriodStatsProvider.overrideWith(
            (ref, filter) => Stream.value(_reading()),
          ),
          collectionPeriodStatsProvider.overrideWith(
            (ref, filter) => Stream.value(_collection),
          ),
          collectionStatsProvider.overrideWith(
            (ref) => Stream.value(
              const CollectionStats(
                totalItems: 900,
                totalQuantity: 900,
                readCount: 400,
                unreadCount: 500,
                totalValue: r"$4,150.00",
              ),
            ),
          ),
          seriesCoverImageProvider.overrideWith(
            (ref, id) => Stream.value(null),
          ),
        ],
        child: MaterialApp(
          theme: AppThemes.dark(),
          home: const ShareStatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // However hard the swipe, it moves on by one picture.
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-120, 0),
      4000,
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, "Comics read"), findsOneWidget);

    // The last one starts off screen.
    while (tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
            )
            .onPressed !=
        null) {
      await tester.tap(find.byTooltip("Next"));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(TextButton, "Value"));
    await tester.pumpAndSettle();
    if (Platform.environment["OUT"] case final out?) {
      await tester.runAsync(() async {
        final layer = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final image = await layer.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File("$out/page.png").writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    await tester.runAsync(() async {
      await tester.tap(find.text("Share 2"));
      for (var i = 0; i < 50 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    final paths = shared.single.cast<String>();
    expect(paths, [
      endsWith("takion_summary.png"),
      endsWith("takion_value.png"),
    ]);
    for (final path in paths) {
      // The width and height in a PNG's header.
      final header = ByteData.sublistView(File(path).readAsBytesSync(), 16, 24);
      expect(header.getUint32(0), 1080);
      expect(header.getUint32(4), 1920);
    }
  });
}
