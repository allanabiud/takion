import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_cover.dart";
import "package:takion/src/presentation/shared/widgets/wavy_progress.dart";

class ReadingListCard extends ConsumerWidget {
  final LocalReadingList list;
  final VoidCallback onTap;
  final bool? isSelected;
  final bool alreadyExists;
  final ValueChanged<bool?>? onSelected;
  final bool compact;
  final bool flat;
  final double? averageRating;
  final int? ratingCount;
  final bool isMetronBrowse;

  const ReadingListCard({
    super.key,
    required this.list,
    required this.onTap,
    this.isSelected,
    this.alreadyExists = false,
    this.onSelected,
    this.compact = false,
    this.flat = false,
    this.averageRating,
    this.ratingCount,
    this.isMetronBrowse = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(readingListEffectiveStatusProvider(list));
    final status =
        statusAsync.value ??
        (readCount: 0, totalCount: list.items.length, progress: 0.0);
    final progress = status.progress;
    final isCompleted = progress >= 1.0;
    final isFavoriteAsync = ref.watch(isReadingListFavoriteProvider(list.id));
    final isFavorite = isFavoriteAsync.value ?? false;

    String contentTypeLabel;
    switch (list.contentType) {
      case ListContentType.series:
        contentTypeLabel = "Series";
        break;
      case ListContentType.issue:
        contentTypeLabel = "Issues";
        break;
    }

    final itemCount = list.items.length;
    final unitLabel = list.contentType == ListContentType.series
        ? "Series"
        : "Issues";

    final attributionSource = list.metronAttributionSource?.trim();
    final hasAttributionSource =
        attributionSource != null && attributionSource.isNotEmpty;
    final metronListType = list.metronListType?.trim();

    final cardChild = Stack(
      children: [
        InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: alreadyExists && !isMetronBrowse ? 0.6 : 1.0,
            child: Padding(
              padding: compact
                  ? const EdgeInsets.all(8)
                  : const EdgeInsets.all(12),
              child: Row(
                children: [
                  ReadingListCover(
                    list: list,
                    peekOffset: 6,
                    allowRemoteCoverFetch: false,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                list.title,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (alreadyExists)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.secondaryContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.inner,
                                    ),
                                  ),
                                  child: Text(
                                    "Added",
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSecondaryContainer,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            if (isFavorite)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.inner,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.favorite,
                                    size: 13,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            Icon(
                              list.isOrdered
                                  ? Icons.account_tree_outlined
                                  : Icons.grid_view_outlined,
                              size: 16,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              isMetronBrowse && !alreadyExists
                                  ? [
                                      if (metronListType != null &&
                                          metronListType.isNotEmpty)
                                        metronListType,
                                      if (hasAttributionSource)
                                        attributionSource,
                                    ].join(" • ")
                                  : "$itemCount $unitLabel • $contentTypeLabel",
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        if (hasAttributionSource &&
                            (!isMetronBrowse || alreadyExists)) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.inner,
                                  ),
                                ),
                                child: Text(
                                  attributionSource,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onTertiaryContainer,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (isMetronBrowse && !alreadyExists)
                          if (averageRating != null && averageRating! > 0)
                            Row(
                              children: [
                                Icon(
                                  Icons.star,
                                  size: 16,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  "${averageRating!.toStringAsFixed(1)}"
                                  '${ratingCount != null && ratingCount! > 0 ? " ($ratingCount)" : ""}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ],
                            )
                          else
                            const SizedBox.shrink()
                        else if (isCompleted)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppRadius.inner,
                              ),
                            ),
                            child: Text(
                              "Completed",
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        else
                          Column(
                            children: [
                              WavyProgress(value: progress),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  "${(progress * 100).toInt()}% Done",
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isSelected == true || (alreadyExists && !isMetronBrowse))
          Positioned(
            left: 4,
            top: 4,
            child: Icon(
              isSelected == true
                  ? Icons.check_circle
                  : Icons.check_circle_outline,
              color: alreadyExists
                  ? Theme.of(context).colorScheme.outline
                  : Theme.of(context).colorScheme.primary,
              size: 24,
            ),
          ),
      ],
    );

    if (flat) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.cover),
          border: isSelected == true
              ? Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                )
              : Border.all(color: Colors.transparent),
        ),
        margin: EdgeInsets.zero,
        child: cardChild,
      );
    }

    return Card(
      margin: compact
          ? const EdgeInsets.symmetric(horizontal: 4, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.cover),
        side: isSelected == true
            ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: cardChild,
    );
  }
}
