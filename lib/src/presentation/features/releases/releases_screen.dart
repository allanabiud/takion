import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/features/releases/providers/weekly_releases_provider.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class ReleasesScreen extends ConsumerWidget {
  const ReleasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = ref.watch(weeklyReleasesProvider());
    final pulls = ref.watch(currentWeekPullsProvider).value;
    final subscriptions = ref.watch(activeSubscriptionsProvider).value?.length;

    void openThisWeek(PageRouteInfo route) {
      ref.read(selectedWeekProvider.notifier).setDate(DateTime.now());
      context.pushRoute(route);
    }

    final week = weekStart(DateTime.now());
    final wednesday = DateFormatter.weekdayDate(
      DateTime(week.year, week.month, week.day + 3),
    );
    final all = releases.value;

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 4,
          bottom: FloatingNavBar.bottomSpace(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OverviewCard(
              main: OverviewItem(
                icon: Icons.shopping_bag_outlined,
                label: "My pulls this week",
                value: pulls?.length,
                onTap: () => openThisWeek(const MyPullsRoute()),
              ),
              caption: releases.hasError && all == null
                  ? "Releases could not be loaded"
                  : pulls != null && pulls.isEmpty
                  ? "Subscribe to a series to fill this"
                  : "Out $wednesday",
              parts: [
                OverviewItem(
                  icon: Icons.new_releases_outlined,
                  label: "All releases",
                  value: all?.length,
                  onTap: () => openThisWeek(const WeeklyReleasesRoute()),
                ),
                OverviewItem(
                  icon: Icons.looks_one_outlined,
                  label: "New #1s",
                  value: all?.where((issue) => issue.number == "1").length,
                  onTap: () => openThisWeek(const NewFirstIssuesRoute()),
                ),
              ],
            ),
            AnimatedSize(
              duration: AppMotion.of(context, AppMotion.standardDuration),
              curve: AppMotion.standard,
              alignment: Alignment.topCenter,
              child: pulls == null || pulls.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: SectionHeader(
                              title: "Your pulls",
                              onViewAll: () =>
                                  openThisWeek(const MyPullsRoute()),
                            ),
                          ),
                          IssueStrip(issues: pulls),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 24),
            CompactListSection(
              items: [
                CompactListSectionItem(
                  icon: Icons.notifications_outlined,
                  label: "Subscriptions",
                  value: subscriptions?.toString(),
                  onTap: () => context.pushRoute(const SubscriptionsRoute()),
                ),
                CompactListSectionItem(
                  icon: Icons.calendar_month_outlined,
                  label: "FOC calendar",
                  onTap: () => openThisWeek(const FocReleasesRoute()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
