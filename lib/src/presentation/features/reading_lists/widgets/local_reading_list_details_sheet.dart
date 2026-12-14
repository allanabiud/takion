import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The header, progress and summary of a reading list.
class LocalReadingListDetailsSheetHeader extends StatelessWidget {
  const LocalReadingListDetailsSheetHeader({
    super.key,
    required this.list,
    this.metronDetail,
    required this.progress,
    this.favorite,
    required this.actions,
  });

  final LocalReadingList list;
  final MetronReadingListDetail? metronDetail;
  final ReadingListProgress progress;
  final Widget? favorite;
  final Widget actions;

  /// The kind of list and where it comes from, at each end of a line, and who
  /// made it below.
  List<Widget> _buildMeta() {
    final host = Uri.tryParse(
      metronDetail?.attributionUrl ?? list.metronAttributionUrl ?? "",
    )?.host;
    final source =
        (metronDetail?.attributionSource ?? list.metronAttributionSource)
            ?.trim() ??
        "";
    final username = metronDetail?.username?.trim() ?? "";
    final line = [
      (metronDetail?.listType ?? list.metronListType)?.trim() ?? "",
      source.isNotEmpty ? source : host ?? "",
    ].where((part) => part.isNotEmpty).toList();
    return [
      if (line.length == 1) DetailMetaText(line.single),
      if (line.length == 2)
        Row(
          spacing: 16,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final part in line) Flexible(child: DetailMetaText(part)),
          ],
        ),
      if (username.isNotEmpty) DetailMetaText("@$username"),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final description = list.description.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSheetHeader(
          title: list.title,
          meta: _buildMeta(),
          favorite: favorite,
          actions: actions,
        ),
        SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: DetailLayout.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const VGap(DetailLayout.sectionGap),
              TitledSection(
                title: "Progress",
                child: SpinesWithCount(
                  total: progress.totalCount,
                  read: progress.readCount,
                  height: 28,
                ),
              ),
              if (description.isNotEmpty) ...[
                const VGap(DetailLayout.sectionGap),
                ExpandableDescription(description: description),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
