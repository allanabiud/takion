import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_card.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/series/series_card.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class ReadingListGridItem extends ConsumerWidget {
  final LocalReadingListItem item;
  final VoidCallback onTap;
  final bool isEditing;
  final bool isSelected;
  final VoidCallback? onRemove;

  const ReadingListGridItem({
    super.key,
    required this.item,
    required this.onTap,
    this.isEditing = false,
    this.isSelected = false,
    this.onRemove,
  });

  /// Three to a row, with room for names of two lines at any text size.
  static SliverGridDelegate gridDelegate(BuildContext context) {
    final spacing = CoverCard.gapOf(context);
    final width =
        (MediaQuery.sizeOf(context).width -
            2 * AppSpacing.of(context).size(16) -
            2 * spacing) /
        3;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      mainAxisExtent: CoverCard.heightFor(
        context,
        names: const ["1\n2"],
        width: width,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stored = ref
        .watch(readingListItemMetadataProvider(item.metadataKey))
        .value;
    final isReadAsync = ref.watch(
      readingListItemEffectiveReadStatusProvider(item),
    );
    final effectiveIsRead = isReadAsync.value ?? item.isRead;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedScale(
          scale: isSelected ? 0.95 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: isSelected ? const EdgeInsets.all(4) : EdgeInsets.zero,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.group),
                border: isSelected
                    ? Border.all(color: theme.colorScheme.primary, width: 1.5)
                    : null,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCard(ref, stored, isRead: effectiveIsRead),
                  if (isSelected)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (isEditing)
          Positioned(
            top: -4,
            right: -4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(
                    color: theme.colorScheme.surface,
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 12,
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCard(WidgetRef ref, Object? stored, {required bool isRead}) {
    final id = item.metronId;
    if (item.isSeries) {
      final details = stored is SeriesDetails ? stored : null;
      return SeriesCard(
        series: SeriesList(
          id: id,
          name: details?.name ?? (item.hasName ? item.seriesName! : "Series"),
          yearBegan: details?.yearBegan ?? item.yearBegan,
          volume: details?.volume ?? item.seriesVolume,
          issueCount: details?.issueCount,
          seriesType: details?.seriesType?.name,
        ),
        imageUrl: details?.image,
        onTap: onTap,
        width: double.infinity,
        isRead: isRead,
        role: item.role,
      );
    }

    final details = stored is IssueDetails ? stored : null;
    final storedName = details?.series?.name.trim() ?? "";
    final name = storedName.isNotEmpty
        ? storedName
        : item.hasName
        ? item.seriesName!
        : "Issue";
    final number = details?.number ?? item.issueNumber?.trim() ?? "";
    final status = ref.watch(issueCollectionStatusProvider(id));
    return IssueCard(
      issueId: id > 0 ? id : null,
      imageUrl: details?.image,
      title: number.isEmpty ? name : "$name #$number",
      seriesId: details?.series?.id ?? item.seriesId,
      seriesName: name,
      issueNumber: number,
      onTap: onTap,
      width: double.infinity,
      isRead: isRead,
      isCollected: status?.isCollected ?? false,
      isWishlisted: status?.isWishlisted ?? false,
      releaseDate:
          details?.storeDate ??
          details?.coverDate ??
          item.storeDate ??
          item.coverDate,
      role: item.role,
      compact: true,
    );
  }
}
