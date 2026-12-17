import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/features/series/providers/subscription_cards_hydrater.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/series/widgets/subscription_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  ConsumerState<SubscriptionsScreen> createState() =>
      _SubscriptionsScreenState();
}

enum _Filter {
  all("All"),
  ongoing("Ongoing"),
  ended("Ended");

  const _Filter(this.label);

  final String label;
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen>
    with SingleTickerProviderStateMixin {
  bool _isSearching = false;
  final _searchController = TextEditingController();
  late final _tabs = TabController(length: _Filter.values.length, vsync: this);

  @override
  void initState() {
    super.initState();
    unawaited(_fetchMissing());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabs.dispose();
    super.dispose();
  }

  /// Fetches names and whether a series has ended, where they are not known.
  /// The page updates as they arrive.
  Future<void> _fetchMissing() async {
    final hydrater = ref.read(subscriptionCardsHydraterProvider);
    final subscribed = await ref.read(subscribedSeriesProvider.future);
    await hydrater.run(
      nameless: [
        for (final item in subscribed)
          if (!item.hasName) item.series.id,
      ],
      quiet: [
        for (final item in subscribed)
          if (item.isQuiet) item.series.id,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final subscribed = ref.watch(subscribedSeriesProvider);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: _isSearching ? 0 : null,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: "Search series...",
                  border: InputBorder.none,
                  isDense: true,
                  filled: false,
                  suffixIcon: IconButton(
                    tooltip: "Close search",
                    iconSize: 28,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() {
                        _isSearching = false;
                        _searchController.clear();
                      });
                    },
                  ),
                ),
              )
            : const Text("Subscriptions"),
        actions: _isSearching
            ? null
            : [
                IconButton(
                  tooltip: "Search",
                  onPressed: () => setState(() => _isSearching = true),
                  icon: const Icon(Icons.search),
                ),
              ],
        bottom: ConnectedTabBar(
          controller: _tabs,
          labels: [for (final filter in _Filter.values) filter.label],
        ),
      ),
      body: subscribed.when(
        loading: () => const RowsSkeleton(),
        error: (error, _) => const AsyncStatePanel.error(
          errorMessage: "Failed to load subscriptions",
        ),
        data: (subscribed) => subscribed.isEmpty
            ? const EmptyContentState(
                icon: Icons.notifications_outlined,
                message: "No subscriptions.",
              )
            : TabBarView(
                controller: _tabs,
                children: [
                  for (final filter in _Filter.values)
                    _SubscriptionsTab(
                      filter: filter,
                      subscribed: subscribed,
                      query: _searchController.text,
                      onRefresh: _fetchMissing,
                    ),
                ],
              ),
      ),
    );
  }
}

class _SubscriptionsTab extends ConsumerStatefulWidget {
  const _SubscriptionsTab({
    required this.filter,
    required this.subscribed,
    required this.query,
    required this.onRefresh,
  });

  final _Filter filter;
  final List<SubscribedSeries> subscribed;
  final String query;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_SubscriptionsTab> createState() => _SubscriptionsTabState();
}

class _SubscriptionsTabState extends ConsumerState<_SubscriptionsTab> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(SortPreferenceContext.subscriptions),
    );
    final query = widget.query.toLowerCase().trim();
    final shown = sortSubscriptions([
      for (final item in widget.subscribed)
        if (filter == _Filter.all || item.isEnded == (filter == _Filter.ended))
          if (query.isEmpty || item.series.name.toLowerCase().contains(query))
            item,
    ], sortOption);

    return Stack(
      children: [
        ExpressiveRefreshIndicator(
          onRefresh: widget.onRefresh,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (shown.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: query.isEmpty
                      ? EmptyContentState(
                          icon: Icons.notifications_outlined,
                          message: filter == _Filter.ended
                              ? "None of your series have ended."
                              : "All your series have ended.",
                        )
                      : EmptyContentState(
                          icon: Icons.search_off,
                          message: 'No series match "${widget.query.trim()}"',
                        ),
                )
              else ...[
                PinnedListHeader(
                  child: ListHeader(
                    count: shown.length,
                    unit: "series",
                    pluralUnit: "series",
                    sortLabel: contentSortLabel(sortOption),
                    onSortTap: () => showSortBottomSheet(
                      context,
                      ref,
                      SortPreferenceContext.subscriptions,
                      contentSortLabel,
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, index) => SubscriptionListTile(
                    key: ValueKey(shown[index].series.id),
                    subscription: shown[index],
                    isFirst: index == 0,
                    isLast: index == shown.length - 1,
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 88 + MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          child: ScrollToTopFab(controller: _scrollController),
        ),
      ],
    );
  }
}
