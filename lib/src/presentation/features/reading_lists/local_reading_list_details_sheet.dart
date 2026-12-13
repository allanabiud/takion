import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The header, progress and summary of a reading list.
class LocalReadingListDetailsSheetHeader extends StatelessWidget {
  const LocalReadingListDetailsSheetHeader({
    super.key,
    required this.list,
    this.metronDetail,
    required this.progress,
    required this.readCount,
    required this.totalCount,
    this.favorite,
    required this.actions,
  });

  final LocalReadingList list;
  final MetronReadingListDetail? metronDetail;
  final double progress;
  final int readCount;
  final int totalCount;
  final Widget? favorite;
  final Widget actions;

  /// The kind of list, where it comes from and who made it.
  String get _origin {
    final host = Uri.tryParse(
      metronDetail?.attributionUrl ?? list.metronAttributionUrl ?? "",
    )?.host;
    final source =
        metronDetail?.attributionSource ?? list.metronAttributionSource;
    final username = metronDetail?.username?.trim() ?? "";
    return [
          metronDetail?.listType ?? list.metronListType,
          if (source != null && source.trim().isNotEmpty) source else host,
          if (username.isNotEmpty) "@$username",
        ].nonNulls
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join("  ·  ");
  }

  @override
  Widget build(BuildContext context) {
    final description = list.description.trim();
    final origin = _origin;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSheetHeader(
          title: list.title,
          meta: [if (origin.isNotEmpty) DetailMetaText(origin)],
          favorite: favorite,
          actions: actions,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DetailLayout.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: DetailLayout.sectionGap),
              TitledSection(
                title: "Progress",
                child: SpinesWithCount(
                  total: totalCount,
                  read: readCount,
                  height: 28,
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: DetailLayout.sectionGap),
                ExpandableDescription(description: description),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
