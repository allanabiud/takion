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

/// The first comic of a list, with the edges of the next two behind it, like
/// comics standing on a shelf.
class ReadingListCover extends ConsumerWidget {
  const ReadingListCover({
    super.key,
    required this.list,
    this.coverWidth = 76,
    this.edgeWidth = 12,
    this.corners = CoverRow.comicCorners,
    this.iconSize = 22,
  });

  final LocalReadingList list;
  final double coverWidth;

  /// How much shows of the second and third comic.
  final double edgeWidth;

  /// The corners of the first cover.
  final BorderRadius corners;
  final double iconSize;

  static const double _gap = 3;

  /// The width of the whole shelf. It takes its height from its parent.
  static double widthFor({double coverWidth = 76, double edgeWidth = 12}) =>
      coverWidth + 2 * (edgeWidth + _gap);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final items = list.items.take(3).toList();

    Widget cover(int index, BorderRadius corners) => EntityCover(
      // The edges are not worth a request each.
      imageUrl: readingListItemCover(ref, items[index], fetches: index == 0),
      placeholderLabel: index == 0 ? initials(list.title) : "",
      corners: corners,
      iconSize: index == 0 ? iconSize : 0,
      syncStatus: index == 0 ? list.syncStatus : null,
      cacheWidth: (coverWidth * 3).round(),
    );
    Widget empty(BorderRadius corners, {Widget? child}) => DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: corners,
      ),
      child: child,
    );
    final edge = BorderRadius.circular(AppRadius.inner);

    return SizedBox(
      width: widthFor(coverWidth: coverWidth, edgeWidth: edgeWidth),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          SizedBox(
            width: coverWidth,
            child: items.isEmpty
                ? empty(
                    corners,
                    child: Icon(
                      Icons.list_alt_outlined,
                      size: iconSize + 4,
                      color: colors.onSurfaceVariant,
                    ),
                  )
                : cover(0, corners),
          ),
          for (var i = 1; i < 3; i++)
            SizedBox(
              width: edgeWidth,
              child: i < items.length ? cover(i, edge) : empty(edge),
            ),
        ],
      ),
    );
  }
}
