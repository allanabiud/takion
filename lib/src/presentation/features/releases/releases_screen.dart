import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/library/providers/shelf_covers_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

enum _Week {
  last("Last week", -7),
  current("This week", 0),
  next("Next week", 7);

  const _Week(this.label, this.days);

  final String label;
  final int days;

  DateTime get start {
    final week = weekStart(DateTime.now());
    return DateTime(week.year, week.month, week.day + days);
  }
}

@RoutePage()
class ReleasesScreen extends ConsumerStatefulWidget {
  const ReleasesScreen({super.key});

  @override
  ConsumerState<ReleasesScreen> createState() => _ReleasesScreenState();
}

class _ReleasesScreenState extends ConsumerState<ReleasesScreen> {
  var _week = _Week.current;

  void _open(PageRouteInfo route) {
    ref.read(selectedWeekProvider.notifier).setDate(_week.start);
    context.pushRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    final start = _week.start;
    final releases = ref.watch(weeklyReleasesProvider(start));
    final pulls = ref.watch(pullsIssuesForWeekProvider(start));
    final subscriptions = ref.watch(activeSubscriptionsProvider).value?.length;
    final subscribed = ref.watch(shelfCoversProvider(Shelf.subscribed)).value;

    final pullIds = {
      for (final issue in pulls.value ?? <IssueList>[]) issue.id,
    };
    final all = releases.value;
    final hasFailed = all == null && releases.hasError;
    // The pulls are already on the page, so other comics come first.
    final othersFirst = [
      for (final isPull in [false, true])
        for (final issue in all ?? const <IssueList>[])
          if (pullIds.contains(issue.id) == isPull) issue,
    ];
    final firsts = [
      for (final issue in all ?? const <IssueList>[])
        if (issue.number == "1") issue,
    ];
    List<String>? covers(List<IssueList> issues) => all == null
        ? null
        : [
            for (final issue in issues)
              if (issue.image?.trim() case final image? when image.isNotEmpty)
                image,
          ];

    final weekEntries = [
      ShelfEntry(
        icon: Icons.new_releases_outlined,
        label: "All releases",
        count: all?.length,
        covers: covers(othersFirst),
        hasFailed: hasFailed,
        onTap: () => _open(const WeeklyReleasesRoute()),
      ),
      ShelfEntry(
        icon: Icons.looks_one_outlined,
        label: "New #1s",
        count: all == null ? null : firsts.length,
        covers: covers(firsts),
        hasFailed: hasFailed,
        onTap: () => _open(const NewFirstIssuesRoute()),
      ),
    ];

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Weeks, so they stay where they are rather than turning into pages
          // to swipe between.
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ConnectedButtonGroup(
              buttons: [
                for (final week in _Week.values)
                  ConnectedButton(value: week, label: week.label),
              ],
              selected: _week,
              onSelected: (week) => setState(() => _week = week),
            ),
          ),
          Expanded(
            child: ExpressiveRefreshIndicator(
              onRefresh: () =>
                  ref.refresh(weeklyReleasesProvider(start).future),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: 8,
                  bottom: FloatingDock.bottomSpace(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.of(context, AppMotion.fadeDuration),
                      child: Column(
                        key: ValueKey(_week),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PullsHeader(
                            date: DateTime(
                              start.year,
                              start.month,
                              start.day + 3,
                            ),
                            count: pulls.value?.length,
                            onTap: () => _open(const MyPullsRoute()),
                          ),
                          const VGap(12),
                          if (pulls.value case final issues?)
                            issues.isEmpty
                                ? _NoPulls(
                                    onTap: () => context.pushRoute(
                                      const SubscriptionsRoute(),
                                    ),
                                  )
                                : IssueStrip(issues: issues)
                          else if (releases.hasError)
                            SpacedPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: EmptyContentState(
                                icon: Icons.cloud_off_outlined,
                                message: "Releases could not be loaded.",
                                actionLabel: "Try again",
                                onAction: () => ref.invalidate(
                                  weeklyReleasesProvider(start),
                                ),
                              ),
                            )
                          else
                            const IssueStrip.loading(),
                          const VGap(24),
                          TileGroup(
                            rows: [
                              [
                                (corners) => ShelfTile(
                                  entry: ShelfEntry(
                                    icon: Icons.notifications_outlined,
                                    label: "Subscriptions",
                                    count: subscriptions,
                                    covers: subscribed,
                                    onTap: () => context.pushRoute(
                                      const SubscriptionsRoute(),
                                    ),
                                  ),
                                  isWide: true,
                                  corners: corners,
                                ),
                              ],
                            ],
                          ),
                          const VGap(16),
                          TileGroup(
                            rows: [
                              ...ShelfTile.arrange(context, weekEntries),
                              [
                                (corners) => PageLinkTile(
                                  icon: Icons.calendar_month_outlined,
                                  label: "Final order cutoffs",
                                  corners: corners,
                                  onTap: () => _open(const FocReleasesRoute()),
                                ),
                              ],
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
        ],
      ),
    );
  }
}

/// The day the week's comics come out, as a leaf of a calendar, and how many of
/// them are the user's.
class _PullsHeader extends StatelessWidget {
  const _PullsHeader({
    required this.date,
    required this.count,
    required this.onTap,
  });

  final DateTime date;
  final int? count;
  final VoidCallback onTap;

  String get _when {
    final now = DateTime.now();
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return switch (days) {
      0 => "Out today",
      1 => "Out tomorrow",
      -1 => "Out since yesterday",
      > 0 => "Out in $days days",
      _ => "Out now",
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: SpacedPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          spacing: 14,
          children: [
            Semantics(
              label: DateFormatter.weekdayDate(date),
              excludeSemantics: true,
              child: Container(
                constraints: const BoxConstraints(minWidth: 60),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.cover),
                ),
                clipBehavior: Clip.antiAlias,
                child: IntrinsicWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(
                        color: colors.primary,
                        child: SpacedPadding(
                          padding: context.spaced(
                            const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                          ),
                          child: Text(
                            DateFormat.MMM().format(date),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      SpacedPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          "${date.day}",
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Text(
                          "My pulls",
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (count case final count? when count > 0)
                        CountBadge("$count"),
                    ],
                  ),
                  Text(
                    _when,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.primary),
          ],
        ),
      ),
    );
  }
}

class _NoPulls extends StatelessWidget {
  const _NoPulls({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return GroupedSurface(
      isFirst: true,
      isLast: true,
      onTap: onTap,
      child: SpacedPadding(
        padding: const EdgeInsets.all(16),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: ShapeDecoration(
                color: colors.secondaryContainer,
                shape: const CircleBorder(),
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                color: colors.onSecondaryContainer,
              ),
            ),
            Expanded(
              child: Text(
                "Nothing to pull. Comics of the series you subscribe to "
                "show up here.",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
