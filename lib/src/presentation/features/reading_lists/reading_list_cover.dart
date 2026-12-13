import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_cached_metadata_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The stored cover of an issue or series in a list.
String? readingListItemCover(WidgetRef ref, LocalReadingListItem item) {
  final cached = ref
      .watch(
        readingListItemCachedMetadataProvider((
          targetId: item.targetId,
          isSeries: item.isSeries,
        )),
      )
      .value;
  final image = switch (cached) {
    IssueDetails(:final image) => image,
    SeriesDetails(:final image) => image,
    _ => null,
  };
  if (image != null && image.trim().isNotEmpty) return image.trim();
  if (!item.isSeries) return null;
  final id = int.tryParse(item.targetId.replaceAll(RegExp(r"\D"), "")) ?? 0;
  return ref.watch(seriesCoverImageProvider(id)).value;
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
      imageUrl: readingListItemCover(ref, items[index]),
      placeholderLabel: index == 0 ? initials(list.title) : null,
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
