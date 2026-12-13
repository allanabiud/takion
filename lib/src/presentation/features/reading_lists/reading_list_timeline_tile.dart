import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_cached_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/series/series_list_tile.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:timelines_plus/timelines_plus.dart";

class ReadingListTimelineTile extends ConsumerWidget {
  final LocalReadingList list;
  final int index;
  final LocalReadingListItem item;
  final Color roleColor;
  final bool isEditing;
  final bool isSelected;
  final bool isRemoving;
  final bool allowRemoteHydration;
  final VoidCallback? onSelected;
  final VoidCallback? onRemove;

  const ReadingListTimelineTile({
    super.key,
    required this.list,
    required this.index,
    required this.item,
    required this.roleColor,
    this.isEditing = false,
    this.isSelected = false,
    this.isRemoving = false,
    this.allowRemoteHydration = false,
    this.onSelected,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isReadAsync = ref.watch(
      readingListItemEffectiveReadStatusProvider(item),
    );
    final isRead = isReadAsync.value ?? item.isRead;
    final id = int.tryParse(item.targetId.replaceAll(RegExp(r"^.*-"), "")) ?? 0;

    String fallbackName([String prefix = "Issue"]) {
      final seriesName = item.seriesName?.trim();
      if (seriesName != null && seriesName.isNotEmpty) return seriesName;
      return id > 0 ? "$prefix #$id" : prefix;
    }

    IssueList fallbackIssue([int? withId]) {
      final effectiveId = withId ?? id;
      final seriesName = item.seriesName?.trim();
      return IssueList(
        id: effectiveId > 0 ? effectiveId : null,
        name: fallbackName(),
        number: item.issueNumber ?? "",
        series:
            item.seriesId != null && seriesName != null && seriesName.isNotEmpty
            ? Series(
                id: item.seriesId!,
                name: seriesName,
                volume: item.seriesVolume,
                yearBegan: item.yearBegan,
              )
            : null,
        image: null,
        coverDate: item.coverDate,
        storeDate: item.storeDate,
        modified: null,
      );
    }

    final metadataAsync = allowRemoteHydration
        ? ref.watch(
                readingListItemMetadataProvider((
                  targetId: item.targetId,
                  isSeries: item.isSeries,
                )),
              )
              as AsyncValue<Object?>
        : ref.watch(
            readingListItemCachedMetadataProvider((
              targetId: item.targetId,
              isSeries: item.isSeries,
            )),
          );

    bool prevIsRead = false;
    if (index - 1 > 0 && index - 2 < list.items.length) {
      final prevItem = list.items[index - 2];
      final prevReadAsync = ref.watch(
        readingListItemEffectiveReadStatusProvider(prevItem),
      );
      prevIsRead = prevReadAsync.value ?? prevItem.isRead;
    }

    final contents = metadataAsync.when(
      data: (cachedMetadata) {
        if (item.isSeries) {
          SeriesList series;
          if (cachedMetadata is SeriesDetails) {
            series = SeriesList(
              id: cachedMetadata.id,
              name: cachedMetadata.name,
              yearBegan: cachedMetadata.yearBegan,
              volume: cachedMetadata.volume,
              issueCount: cachedMetadata.issueCount,
              modified: cachedMetadata.modified,
              seriesType: cachedMetadata.seriesType?.name,
            );
          } else {
            series = SeriesList(
              id: id,
              name: item.seriesName?.trim().isNotEmpty == true
                  ? item.seriesName!
                  : (id > 0 ? "Series #$id" : "Series"),
              yearBegan: item.yearBegan,
              volume: item.seriesVolume,
            );
          }

          return SeriesListTile(
            series: series,
            horizontalPadding: 0,
            role: item.role,
            isRead: isRead,
          );
        }

        IssueList issue;
        if (cachedMetadata is IssueDetails) {
          final issueSeries = cachedMetadata.series;
          final series = issueSeries == null
              ? null
              : Series(
                  id: issueSeries.id,
                  name: issueSeries.name,
                  volume: issueSeries.volume,
                  yearBegan: issueSeries.yearBegan,
                );
          issue = IssueList(
            id: cachedMetadata.id,
            name: issueSeries?.name.trim().isNotEmpty == true
                ? issueSeries!.name
                : (id > 0 ? "Issue #$id" : "Issue"),
            number: cachedMetadata.number,
            series: series,
            image: cachedMetadata.image,
            coverDate: cachedMetadata.coverDate ?? item.coverDate,
            storeDate: cachedMetadata.storeDate ?? item.storeDate,
            modified: cachedMetadata.modified,
          );
        } else {
          issue = fallbackIssue(id);
        }

        return IssueListTile(
          issue: issue,
          selected: isSelected,
          horizontalPadding: 0,
          role: item.role,
          allowRemoteHydration: false,
        );
      },
      loading: () => item.isSeries
          ? SeriesListTile(
              series: SeriesList(
                id: id,
                name: item.seriesName?.trim().isNotEmpty == true
                    ? item.seriesName!
                    : (id > 0 ? "Series #$id" : "Series"),
                yearBegan: item.yearBegan,
                volume: item.seriesVolume,
              ),
              horizontalPadding: 0,
              role: item.role,
              isRead: isRead,
            )
          : IssueListTile(
              issue: fallbackIssue(id),
              horizontalPadding: 0,
              role: item.role,
              allowRemoteHydration: false,
            ),
      error: (_, _) => item.isSeries
          ? SeriesListTile(
              series: SeriesList(
                id: id,
                name: item.seriesName?.trim().isNotEmpty == true
                    ? item.seriesName!
                    : (id > 0 ? "Series #$id" : "Series"),
                yearBegan: item.yearBegan,
                volume: item.seriesVolume,
              ),
              horizontalPadding: 0,
              role: item.role,
              isRead: isRead,
            )
          : IssueListTile(
              issue: fallbackIssue(id),
              horizontalPadding: 0,
              role: item.role,
              allowRemoteHydration: false,
            ),
    );

    final unreadConnectorColor = theme.colorScheme.outline;

    if (isEditing) {
      return AnimatedSize(
        duration: AppMotion.of(context, AppMotion.fadeDuration),
        child: AnimatedOpacity(
          duration: AppMotion.of(context, AppMotion.fadeDuration),
          opacity: isRemoving ? 0 : 1,
          child: GroupedSurface(
            isFirst: index == 1,
            isLast: index == list.items.length,
            selected: isSelected,
            onTap: onSelected,
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index - 1,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 24),
                    child: Icon(Icons.drag_indicator_rounded),
                  ),
                ),
                Expanded(child: IgnorePointer(child: contents)),
                if (onRemove != null)
                  IconButton(
                    tooltip: "Remove from list",
                    icon: const Icon(Icons.delete_outline),
                    color: theme.colorScheme.error,
                    onPressed: onRemove,
                  )
                else
                  SelectionMark(isSelected: isSelected),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      );
    }

    final nextRoleColor = index < list.items.length
        ? RoleBadge.accent(context, list.items[index].role)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TimelineTile(
        nodeAlign: TimelineNodeAlign.start,
        node: TimelineNode(
          indicator: DotIndicator(
            size: 28,
            color: isRead ? roleColor : Colors.transparent,
            border: Border.all(
              color: isRead ? roleColor : unreadConnectorColor,
              width: 2,
            ),
            child: isRead
                ? Icon(Icons.check, size: 16, color: theme.colorScheme.surface)
                : Center(
                    child: Text(
                      "$index",
                      style: TextStyle(
                        color: unreadConnectorColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
          ),
          startConnector: index - 1 == 0
              ? null
              : (prevIsRead
                    ? SolidLineConnector(color: roleColor, thickness: 3)
                    : DashedLineConnector(
                        color: unreadConnectorColor,
                        thickness: 3,
                        dash: 2,
                        gap: 2,
                      )),
          endConnector: index - 1 == list.items.length - 1
              ? null
              : (isRead
                    ? (nextRoleColor == null
                          ? SolidLineConnector(color: roleColor, thickness: 3)
                          : DecoratedLineConnector(
                              thickness: 3,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.4, 1.0],
                                  colors: [roleColor, nextRoleColor],
                                ),
                              ),
                            ))
                    : DashedLineConnector(
                        color: unreadConnectorColor,
                        thickness: 3,
                        dash: 2,
                        gap: 2,
                      )),
        ),
        contents: contents,
      ),
    );
  }
}
