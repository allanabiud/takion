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
              const SectionHeader(title: "Progress"),
              const SizedBox(height: 12),
              _buildProgress(context),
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

  Widget _buildProgress(BuildContext context) {
    final theme = Theme.of(context);
    final noun = list.contentType == ListContentType.series
        ? "series"
        : "issues";

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                "$readCount of $totalCount $noun read",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              "${(progress * 100).toInt()}%",
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress,
          minHeight: 8,
          borderRadius: BorderRadius.circular(6),
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          color: progress == 1 ? Colors.green : theme.colorScheme.primary,
        ),
      ],
    );
  }
}
