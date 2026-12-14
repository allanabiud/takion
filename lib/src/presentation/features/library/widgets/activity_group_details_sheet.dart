import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/widgets/activity_log_group.dart";
import "package:takion/src/presentation/shared/widgets/takion_bottom_sheet.dart";

Future<void> showActivityGroupDetailsSheet(
  BuildContext context,
  ActivityLogGroup group,
) {
  return TakionBottomSheet.show(
    context: context,
    title: _titleForSheet(group),
    titleHeader: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _titleForSheet(group),
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormatter.comicTimeDate(group.latestTimestamp),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
    child: ListView.builder(
      shrinkWrap: true,
      itemCount: group.events.length,
      itemBuilder: (context, index) {
        final event = group.events[index];
        final name = event.seriesName?.trim() ?? "";
        final number = event.issueNumber?.trim() ?? "";
        return IssueListTile(
          issue: IssueList(
            id: event.issueId,
            name: name.isEmpty && number.isEmpty
                ? "Issue #${event.issueId}"
                : name,
            number: number,
            series: null,
            coverDate: null,
            storeDate: null,
            image: event.imageUrl,
            modified: null,
          ),
          allowRemoteHydration: false,
          horizontalPadding: 0,
          isFirst: index == 0,
          isLast: index == group.events.length - 1,
          onTap: () {
            Navigator.of(context).pop();
            context.pushRoute(
              IssueDetailsRoute(
                issueId: event.issueId,
                initialImageUrl: event.imageUrl,
              ),
            );
          },
        );
      },
    ),
  );
}

String _titleForSheet(ActivityLogGroup group) {
  final count = group.count;
  final seriesName = group.seriesName?.trim().isNotEmpty == true
      ? group.seriesName!.trim()
      : null;

  switch (group.type) {
    case ActivityEventType.collected:
      return seriesName != null
          ? 'Added $count ${count == 1 ? 'issue' : 'issues'} of $seriesName'
          : 'Added $count ${count == 1 ? 'issue' : 'issues'}';
    case ActivityEventType.uncollected:
      return seriesName != null
          ? 'Removed $count ${count == 1 ? 'issue' : 'issues'} of $seriesName'
          : 'Removed $count ${count == 1 ? 'issue' : 'issues'}';
    case ActivityEventType.read:
      return seriesName != null
          ? 'Read $count ${count == 1 ? 'issue' : 'issues'} of $seriesName'
          : 'Read $count ${count == 1 ? 'issue' : 'issues'}';
    case ActivityEventType.unread:
      return seriesName != null
          ? 'Marked $count ${count == 1 ? 'issue' : 'issues'} of $seriesName as unread'
          : 'Marked $count ${count == 1 ? 'issue' : 'issues'} as unread';
    case ActivityEventType.wishlisted:
      return seriesName != null
          ? 'Added $count ${count == 1 ? 'issue' : 'issues'} of $seriesName to wishlist'
          : 'Added $count ${count == 1 ? 'issue' : 'issues'} to wishlist';
    case ActivityEventType.unwishlisted:
      return seriesName != null
          ? 'Removed $count ${count == 1 ? 'issue' : 'issues'} of $seriesName from wishlist'
          : 'Removed $count ${count == 1 ? 'issue' : 'issues'} from wishlist';
    case ActivityEventType.rated:
      return 'Rated $count ${count == 1 ? 'issue' : 'issues'}';
    case ActivityEventType.subscribed:
      return 'Subscribed to $count ${count == 1 ? 'series' : 'series'}';
    case ActivityEventType.unsubscribed:
      return 'Unsubscribed from $count ${count == 1 ? 'series' : 'series'}';
    case ActivityEventType.favorited:
      return 'Favorited $count ${count == 1 ? 'item' : 'items'}';
    case ActivityEventType.unfavorited:
      return 'Unfavorited $count ${count == 1 ? 'item' : 'items'}';
    case ActivityEventType.pulled:
      return seriesName != null
          ? 'Added $count ${count == 1 ? 'issue' : 'issues'} of $seriesName to pull list'
          : 'Added $count ${count == 1 ? 'issue' : 'issues'} to pull list';
    case ActivityEventType.unpulled:
      return seriesName != null
          ? 'Removed $count ${count == 1 ? 'issue' : 'issues'} of $seriesName from pull list'
          : 'Removed $count ${count == 1 ? 'issue' : 'issues'} from pull list';
  }
}
