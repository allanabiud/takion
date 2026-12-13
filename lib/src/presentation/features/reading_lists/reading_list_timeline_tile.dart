import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/series/series_list_tile.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// One comic or series of a reading list, as a row of a connected group.
class ReadingListItemRow extends ConsumerWidget {
  const ReadingListItemRow({
    super.key,
    required this.item,
    required this.isFirst,
    required this.isLast,
    this.selected = false,
    this.trailing,
  });

  final LocalReadingListItem item;
  final bool isFirst;
  final bool isLast;
  final bool selected;

  /// Only for comics.
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = item.metronId;
    final stored = ref
        .watch(readingListItemMetadataProvider(item.metadataKey))
        .value;

    if (item.isSeries) {
      final details = stored is SeriesDetails ? stored : null;
      return SeriesListTile(
        series: SeriesList(
          id: id,
          name: details?.name ?? (item.hasName ? item.seriesName! : "Series"),
          yearBegan: details?.yearBegan ?? item.yearBegan,
          volume: details?.volume ?? item.seriesVolume,
          issueCount: details?.issueCount,
          modified: details?.modified,
          seriesType: details?.seriesType?.name,
        ),
        isFirst: isFirst,
        isLast: isLast,
        horizontalPadding: 0,
        role: item.role,
      );
    }

    final details = stored is IssueDetails ? stored : null;
    final series = details?.series;
    final storedName = series?.name.trim() ?? "";
    final name = storedName.isNotEmpty
        ? storedName
        : item.hasName
        ? item.seriesName!
        : "Issue";
    final seriesId = series?.id ?? item.seriesId;
    return IssueListTile(
      issue: IssueList(
        id: id > 0 ? id : null,
        name: name,
        number: details != null && details.number.isNotEmpty
            ? details.number
            : item.issueNumber ?? "",
        series: seriesId == null
            ? null
            : Series(
                id: seriesId,
                name: name,
                volume: series?.volume ?? item.seriesVolume,
                yearBegan: series?.yearBegan ?? item.yearBegan,
              ),
        image: details?.image,
        coverDate: details?.coverDate ?? item.coverDate,
        storeDate: details?.storeDate ?? item.storeDate,
        modified: details?.modified,
      ),
      isFirst: isFirst,
      isLast: isLast,
      selected: selected,
      horizontalPadding: 0,
      role: item.role,
      allowRemoteHydration: false,
      trailing: trailing,
    );
  }
}

/// A step of an ordered reading list: its number on the line that runs down
/// the side of the rows, filled in as far as the user has read.
class ReadingListTimelineTile extends ConsumerWidget {
  const ReadingListTimelineTile({
    super.key,
    required this.items,
    required this.index,
  });

  final List<LocalReadingListItem> items;

  /// Counted from 0.
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    bool isRead(int index) {
      final item = items[index];
      return ref
              .watch(readingListItemEffectiveReadStatusProvider(item))
              .value ??
          item.isRead;
    }

    Color line({required bool isDone}) =>
        isDone ? colors.primary : colors.surfaceContainerHighest;

    final isFirst = index == 0;
    final isLast = index == items.length - 1;
    final isDone = isRead(index);
    return SpacedPadding(
      padding: const EdgeInsets.only(left: 8, right: 16),
      child: TimelineRail(
        above: isFirst ? null : line(isDone: isRead(index - 1)),
        below: isLast ? null : line(isDone: isDone),
        // The space a row keeps around itself.
        topInset: isFirst ? 4 : 0,
        bottomInset: isLast
            ? AppSpacing.of(context).size(12)
            : GroupedSurface.gap,
        mark: _StepMark(number: index + 1, isDone: isDone),
        child: ReadingListItemRow(
          item: items[index],
          isFirst: isFirst,
          isLast: isLast,
        ),
      ),
    );
  }
}

class _StepMark extends StatelessWidget {
  const _StepMark({required this.number, required this.isDone});

  final int number;
  final bool isDone;

  static const double _size = 32;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      label: "Number $number",
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.standardDuration),
        width: _size,
        height: _size,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(5),
        decoration: ShapeDecoration(
          color: isDone ? colors.primary : colors.surfaceContainerHighest,
          shape: isDone ? StatusIndicatorIcons.seal : const CircleBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            "$number",
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: isDone ? colors.onPrimary : colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of a list that is being edited, with a handle to move it.
class ReadingListEditRow extends StatelessWidget {
  const ReadingListEditRow({
    super.key,
    required this.item,
    required this.index,
    required this.count,
    required this.isSelected,
    required this.isRemoving,
    required this.onSelected,
    required this.onRemove,
  });

  final LocalReadingListItem item;
  final int index;
  final int count;
  final bool isSelected;
  final bool isRemoving;
  final VoidCallback onSelected;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedOpacity(
      duration: AppMotion.of(context, AppMotion.fadeDuration),
      opacity: isRemoving ? 0 : 1,
      child: GroupedSurface(
        isFirst: index == 0,
        isLast: index == count - 1,
        selected: isSelected,
        onTap: onSelected,
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 24),
                child: Icon(Icons.drag_indicator_rounded),
              ),
            ),
            Expanded(
              child: IgnorePointer(
                child: ReadingListItemRow(
                  item: item,
                  isFirst: false,
                  isLast: false,
                  selected: isSelected,
                ),
              ),
            ),
            IconButton(
              tooltip: "Remove from list",
              icon: const Icon(Icons.delete_outline),
              color: colors.error,
              onPressed: onRemove,
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
