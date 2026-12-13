import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/activity_log_group.dart";
import "package:takion/src/presentation/features/library/widgets/activity_group_details_sheet.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";
import "package:timelines_plus/timelines_plus.dart";

class ActivityLogGroupTile extends ConsumerWidget {
  final ActivityLogGroup group;
  final bool isFirst;
  final bool isLast;

  const ActivityLogGroupTile({
    super.key,
    required this.group,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final eventColor = _colorForEvent(context, group.type);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: TimelineTile(
        nodeAlign: TimelineNodeAlign.start,
        node: TimelineNode(
          indicator: DotIndicator(
            size: 32,
            color: eventColor.withValues(alpha: 0.12),
            child: Icon(_iconForEvent(group.type), color: eventColor, size: 16),
          ),
          startConnector: isFirst
              ? null
              : SolidLineConnector(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.5,
                  ),
                  thickness: 2,
                ),
          endConnector: isLast
              ? null
              : SolidLineConnector(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.5,
                  ),
                  thickness: 2,
                ),
        ),
        contents: Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 12.0),
          child: Material(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadius.group),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showActivityGroupDetailsSheet(context, group),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleForGroup(),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormatter.comicTimeDate(group.latestTimestamp),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    _buildCoverStrip(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverStrip(BuildContext context) {
    final coverEntries = <({String? url, int issueId})>[];
    final seen = <int>{};
    for (var i = 0; i < group.events.length; i++) {
      final event = group.events[i];
      if (seen.add(event.issueId)) {
        coverEntries.add((url: event.imageUrl, issueId: event.issueId));
      }
    }

    if (coverEntries.isEmpty) return const SizedBox.shrink();

    const width = 48.0;
    const gap = 6.0;
    final corners = BorderRadius.circular(AppRadius.inner);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      // The timeline asks for the height before anything is laid out.
      child: SizedBox(
        height: width * 1.5,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room = ((constraints.maxWidth + gap) / (width + gap)).floor();
            final shown = coverEntries.length <= room
                ? coverEntries.length
                : room - 1;
            return Row(
              spacing: gap,
              children: [
                for (final entry in coverEntries.take(shown))
                  GestureDetector(
                    onTap: () => context.pushRoute(
                      IssueDetailsRoute(
                        issueId: entry.issueId,
                        initialImageUrl: entry.url,
                      ),
                    ),
                    child: SizedBox(
                      width: width,
                      child: EntityCover(
                        imageUrl: entry.url,
                        corners: corners,
                        iconSize: 14,
                      ),
                    ),
                  ),
                // The rest are behind a tap on the tile.
                if (shown < coverEntries.length)
                  Container(
                    width: width,
                    height: width * 1.5,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: corners,
                    ),
                    child: Text(
                      "+${coverEntries.length - shown}",
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.3),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _titleForGroup() {
    final count = group.count;
    final seriesName = group.seriesName?.trim().isNotEmpty == true
        ? group.seriesName!.trim()
        : null;

    switch (group.type) {
      case ActivityEventType.collected:
        return seriesName != null
            ? 'Added $count ${count == 1 ? 'issue' : 'issues'} of $seriesName to collection'
            : 'Added $count ${count == 1 ? 'issue' : 'issues'} to collection';
      case ActivityEventType.uncollected:
        return seriesName != null
            ? 'Removed $count ${count == 1 ? 'issue' : 'issues'} of $seriesName from collection'
            : 'Removed $count ${count == 1 ? 'issue' : 'issues'} from collection';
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

  IconData _iconForEvent(ActivityEventType type) {
    switch (type) {
      case ActivityEventType.collected:
        return Icons.inventory_2;
      case ActivityEventType.uncollected:
        return Icons.remove_circle_outline;
      case ActivityEventType.read:
        return Icons.check_circle;
      case ActivityEventType.unread:
        return Icons.check_circle_outline;
      case ActivityEventType.wishlisted:
        return Icons.turned_in;
      case ActivityEventType.unwishlisted:
        return Icons.turned_in_not;
      case ActivityEventType.rated:
        return Icons.star;
      case ActivityEventType.subscribed:
        return Icons.notifications_active;
      case ActivityEventType.unsubscribed:
        return Icons.notifications_off_outlined;
      case ActivityEventType.favorited:
        return Icons.favorite;
      case ActivityEventType.unfavorited:
        return Icons.favorite_border;
      case ActivityEventType.pulled:
        return Icons.shopping_bag;
      case ActivityEventType.unpulled:
        return Icons.shopping_bag_outlined;
    }
  }

  Color _colorForEvent(BuildContext context, ActivityEventType type) {
    final theme = Theme.of(context);
    switch (type) {
      case ActivityEventType.collected:
        return theme.colorScheme.primary;
      case ActivityEventType.uncollected:
        return theme.colorScheme.outline;
      case ActivityEventType.read:
        return theme.colorScheme.primary;
      case ActivityEventType.unread:
        return theme.colorScheme.outline;
      case ActivityEventType.wishlisted:
        return theme.colorScheme.tertiary;
      case ActivityEventType.unwishlisted:
        return theme.colorScheme.outline;
      case ActivityEventType.rated:
        return theme.colorScheme.tertiary;
      case ActivityEventType.subscribed:
        return theme.colorScheme.primary;
      case ActivityEventType.unsubscribed:
        return theme.colorScheme.outline;
      case ActivityEventType.favorited:
        return theme.colorScheme.primary;
      case ActivityEventType.unfavorited:
        return theme.colorScheme.outline;
      case ActivityEventType.pulled:
        return theme.colorScheme.secondary;
      case ActivityEventType.unpulled:
        return theme.colorScheme.outline;
    }
  }
}
