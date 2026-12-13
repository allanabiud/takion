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
    final out = switch (releases) {
      AsyncValue(:final value?) => "${value.length} comics out, $wednesday",
      AsyncError() => "Releases could not be loaded",
      _ => wednesday,
    };

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 4,
          bottom: FloatingNavBar.bottomSpace(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SummaryCard(
              title: switch (pulls?.length) {
                null => "This week",
                0 => "No pulls this week",
                1 => "1 pull this week",
                final count => "$count pulls this week",
              },
              subtitle: out,
              primary: (
                icon: Icons.shopping_bag,
                label: "My pulls",
                onTap: () => openThisWeek(const MyPullsRoute()),
              ),
              secondary: (
                icon: Icons.new_releases_outlined,
                label: "All releases",
                onTap: () => openThisWeek(const WeeklyReleasesRoute()),
              ),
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
                  icon: Icons.looks_one_outlined,
                  label: "New #1s",
                  onTap: () => openThisWeek(const NewFirstIssuesRoute()),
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
