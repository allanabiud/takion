import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The cover of an issue or series in a list. With [fetches], a missing one is
/// looked up on Metron and shown when it arrives.
String? readingListItemCover(
  WidgetRef ref,
  LocalReadingListItem item, {
  bool fetches = true,
}) {
  final id = item.metronId;
  if (id <= 0) return null;
  if (item.isSeries) return ref.watch(seriesCoverImageProvider(id)).value;
  if (fetches) {
    return watchIssueCover(
      ref,
      known: null,
      issueId: id,
      seriesId: item.seriesId,
    );
  }
  return ref.watch(storedIssueCoverProvider(id)).value;
}

/// The first three comics of a list, fanned out, with blank cards for those
/// that are not known.
class ReadingListCover extends ConsumerWidget {
  const ReadingListCover({
    super.key,
    required this.list,
    this.cardWidth = 54,
    this.iconSize = 18,
    this.radius = AppRadius.inner,
    this.edgeColor,
    this.fetches = true,
  });

  final LocalReadingList list;
  final double cardWidth;
  final double iconSize;
  final double radius;

  /// See [CoverFan.edgeColor].
  final Color? edgeColor;

  /// Whether to look up covers that are missing. The many lists on Metron are
  /// only scrolled past, so those show their covers once all of them are
  /// stored, which happens when a list is opened.
  final bool fetches;

  /// The same for every list, so that the names beside them line up.
  static Size sizeFor(double cardWidth) =>
      CoverFan.sizeFor(count: 3, cardWidth: cardWidth);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    var items = list.items.take(3).toList();
    final covers = [
      for (final item in items)
        readingListItemCover(ref, item, fetches: fetches),
    ];
    if (!fetches && covers.any((cover) => cover == null || cover.isEmpty)) {
      items = const [];
    }

    Widget card(int index) {
      final cover = covers[index];
      if (index > 0 && cover == null) return CoverFanBlank(radius: radius);
      return EntityCover(
        imageUrl: cover,
        placeholderLabel: initials(list.title),
        borderRadius: radius,
        iconSize: iconSize,
        syncStatus: index == 0 ? list.syncStatus : null,
        cacheWidth: (cardWidth * 3).round(),
      );
    }

    return SizedBox.fromSize(
      size: sizeFor(cardWidth),
      child: Center(
        child: CoverFan(
          cardWidth: cardWidth,
          radius: radius,
          edgeColor: edgeColor,
          cards: [
            if (items.isEmpty)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(radius),
                ),
                child: Icon(
                  Icons.list_alt_outlined,
                  size: iconSize + 4,
                  color: colors.onSurfaceVariant,
                ),
              ),
            for (var i = 0; i < items.length; i++) card(i),
            // Until it is known what is in the list, and for short ones.
            for (var i = math.max(items.length, 1); i < 3; i++)
              CoverFanBlank(radius: radius),
          ],
        ),
      ),
    );
  }
}
