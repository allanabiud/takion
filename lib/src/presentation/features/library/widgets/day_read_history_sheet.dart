import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/catalog/entities/issue_list.dart";
import "package:takion/src/domain/catalog/entities/series.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/reading_history_provider.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";
import "package:takion/src/presentation/shared/widgets/list_header.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";
import "package:takion/src/presentation/shared/widgets/takion_bottom_sheet.dart";

Future<void> showDayReadHistorySheet(BuildContext context, DateTime date) {
  return TakionBottomSheet.show(
    context: context,
    title: DateFormatter.comicDate(date),
    child: _DayReadHistoryContent(date: date),
  );
}

class _DayReadHistoryContent extends ConsumerWidget {
  const _DayReadHistoryContent({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(readingHistoryProvider);

    return historyAsync.when(
      loading: () => const SpacedPadding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: StarLoader()),
      ),
      error: (_, _) => const SpacedPadding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text("Could not load read issues.")),
      ),
      data: (allEntries) {
        final targetDay = DateTime(date.year, date.month, date.day);
        final dayEntries = allEntries.where((entry) {
          final local = entry.readAt.toLocal();
          final entryDay = DateTime(local.year, local.month, local.day);
          return entryDay.isAtSameMomentAs(targetDay);
        }).toList()..sort((a, b) => a.readAt.compareTo(b.readAt));

        if (dayEntries.isEmpty) {
          return const SpacedPadding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: EmptyContentState(
              icon: Icons.menu_book_outlined,
              message: "No issues read on this day.",
            ),
          );
        }

        final maxHeight = MediaQuery.sizeOf(context).height * 0.65;
        // Comics read at the same time share a heading and a group.
        final groups = <({String time, List<ReadingHistoryEntry> entries})>[];
        for (final entry in dayEntries) {
          final time = DateFormatter.time(entry.readAt);
          if (groups.isNotEmpty && groups.last.time == time) {
            groups.last.entries.add(entry);
          } else {
            groups.add((time: time, entries: [entry]));
          }
        }
        final items =
            <
              ({
                String? time,
                ReadingHistoryEntry? entry,
                bool isFirst,
                bool isLast,
              })
            >[
              for (final (g, group) in groups.indexed) ...[
                (time: group.time, entry: null, isFirst: g == 0, isLast: false),
                for (final (i, entry) in group.entries.indexed)
                  (
                    time: null,
                    entry: entry,
                    isFirst: i == 0,
                    isLast: i == group.entries.length - 1,
                  ),
              ],
            ];

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListHeader(
              count: dayEntries.length,
              unit: "read issue",
              padding: context.spaced(const EdgeInsets.only(bottom: 8)),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: ListView.builder(
                shrinkWrap: true,
                padding: context.spaced(const EdgeInsets.only(bottom: 8)),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final entry = item.entry;
                  if (entry == null) {
                    return _TimeHeading(item.time!, isFirst: item.isFirst);
                  }

                  final issueList = IssueList(
                    id: entry.issueId > 0 ? entry.issueId : null,
                    name: entry.seriesName,
                    number: entry.issueNumber,
                    series: Series(
                      id: entry.seriesId,
                      name: entry.seriesName,
                      volume: entry.seriesVolume,
                      yearBegan: entry.seriesYearBegan,
                    ),
                    coverDate: entry.coverDate,
                    storeDate: entry.storeDate,
                    image: entry.imageUrl,
                    modified: entry.readAt,
                  );

                  return IssueListTile(
                    issue: issueList,
                    horizontalPadding: 0,
                    isFirst: item.isFirst,
                    isLast: item.isLast,
                    isCollected: entry.issueId > 0,
                    isRead: true,
                    allowRemoteHydration: false,
                    rating: entry.rating,
                    onTap: () {
                      Navigator.of(context).pop();
                      context.pushRoute(
                        IssueDetailsRoute(
                          issueId: entry.issueId,
                          initialImageUrl: entry.imageUrl,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimeHeading extends StatelessWidget {
  const _TimeHeading(this.time, {required this.isFirst});

  final String time;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return SpacedPadding(
      padding: EdgeInsets.fromLTRB(4, isFirst ? 4 : 16, 4, 8),
      child: Row(
        spacing: 6,
        children: [
          Icon(Icons.schedule, size: 16, color: color),
          Flexible(
            child: Text(
              time,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
