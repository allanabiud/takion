import "dart:math" as math;

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_cover.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";

/// The covers of a list for a [ReadingListWall], in the list's order and each
/// once.
///
/// The first three are those a [ReadingListCover] shows, looked up as it
/// does. Beyond them only covers already stored are used, so a wall never
/// asks Metron about the comics of a list one after another.
List<String> readingListWallCovers(
  WidgetRef ref,
  LocalReadingList list, {
  bool fetches = true,
  int count = 12,
}) {
  final candidates = list.items.take(count * 2).toList();
  final storedIds = [
    for (final item in candidates.skip(3))
      if (!item.isSeries && item.metronId > 0) item.metronId,
  ];
  final stored = storedIds.isEmpty
      ? const <int, String>{}
      : ref.watch(storedIssueCoversProvider(storedIds.join(","))).value ??
            const <int, String>{};
  final covers = <String>[];
  for (final (index, item) in candidates.indexed) {
    if (covers.length >= count) break;
    final String? cover;
    if (index < 3) {
      cover = readingListItemCover(ref, item, fetches: fetches);
      // A list being browsed shows its covers once all are stored, as a
      // [ReadingListCover] does, not one by one.
      if (!fetches && (cover == null || cover.isEmpty)) return const [];
    } else if (item.isSeries || item.metronId <= 0) {
      continue;
    } else {
      cover = stored[item.metronId];
    }
    if (cover != null && cover.isNotEmpty && !covers.contains(cover)) {
      covers.add(cover);
    }
  }
  return covers;
}

/// A tilted wall of a list's covers, repeated to fill the space it gets.
/// Without covers it is a wall of blank cards. Draw text on it only where it
/// is faded out.
class ReadingListWall extends StatelessWidget {
  const ReadingListWall({
    super.key,
    required this.covers,
    required this.tileWidth,
    this.degrees = -12,
    this.gap = 6,
  });

  final List<String> covers;
  final double tileWidth;
  final double degrees;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final blank = Theme.of(context).colorScheme.surfaceContainerHighest;
    final pixels = (tileWidth * MediaQuery.devicePixelRatioOf(context)).round();
    // Painted as decorations, without a layer or clip for each cover, as a
    // wall has dozens of them.
    final cards = [
      for (final url in covers)
        DecoratedBox(
          decoration: BoxDecoration(
            color: blank,
            borderRadius: BorderRadius.circular(AppRadius.inner),
            image: DecorationImage(
              image: ResizeImage(
                CachedNetworkImageProvider(url),
                width: pixels,
                policy: ResizeImagePolicy.fit,
              ),
              fit: BoxFit.cover,
            ),
          ),
        ),
      if (covers.isEmpty)
        DecoratedBox(
          decoration: BoxDecoration(
            color: blank,
            borderRadius: BorderRadius.circular(AppRadius.inner),
          ),
        ),
    ];
    final tileHeight = tileWidth * 1.5;

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Large enough to cover the space once it is turned.
            final side = math.sqrt(
              math.pow(constraints.maxWidth, 2) +
                  math.pow(constraints.maxHeight, 2),
            );
            final columns = (side / (tileWidth + gap)).ceil() + 1;
            final rows = (side / (tileHeight + gap)).ceil() + 1;
            return ClipRect(
              child: OverflowBox(
                maxWidth: side,
                maxHeight: side,
                child: Transform.rotate(
                  angle: degrees * math.pi / 180,
                  child: SizedBox.square(
                    dimension: side,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var y = 0; y < rows; y++)
                          for (var x = 0; x < columns; x++)
                            Positioned(
                              // Every other row is half a cover along.
                              left:
                                  x * (tileWidth + gap) -
                                  (y.isOdd ? tileWidth / 2 : 0),
                              top: y * (tileHeight + gap),
                              width: tileWidth,
                              height: tileHeight,
                              child:
                                  cards[(x + y * (columns + 1)) % cards.length],
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
