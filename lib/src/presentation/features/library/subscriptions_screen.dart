import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/features/series/providers/subscription_cards_hydrater.dart";
import "package:takion/src/presentation/features/series/providers/subscriptions_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_subscription_card.dart";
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

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen> {
  bool _isSearching = false;
  _Filter _filter = _Filter.all;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    unawaited(_fetchMissing());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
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
      ),
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      body: subscribed.when(
        loading: () =>
            const ShimmerWidget(child: _SubscriptionSkeletonContent()),
        error: (error, _) => const AsyncStatePanel.error(
          errorMessage: "Failed to load subscriptions",
        ),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<SubscribedSeries> subscribed) {
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(SortPreferenceContext.subscriptions),
    );
    final query = _searchController.text.toLowerCase().trim();
    final shown = {
      for (final item in subscribed)
        if (_filter == _Filter.all ||
            item.isEnded == (_filter == _Filter.ended))
          if (query.isEmpty || item.series.name.toLowerCase().contains(query))
            item.series.id: item,
    };
    final series = sortSeries([
      for (final item in shown.values) item.series,
    ], sortOption);

    if (subscribed.isEmpty) {
      return const EmptyContentState(
        icon: Icons.notifications_outlined,
        message: "No subscriptions.",
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchMissing,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverSpacedPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            sliver: SliverToBoxAdapter(
              child: ConnectedButtonGroup(
                buttons: [
                  for (final filter in _Filter.values)
                    ConnectedButton(value: filter, label: filter.label),
                ],
                selected: _filter,
                onSelected: (filter) => setState(() => _filter = filter),
              ),
            ),
          ),
          if (series.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: query.isEmpty
                  ? EmptyContentState(
                      icon: Icons.notifications_outlined,
                      message: _filter == _Filter.ended
                          ? "None of your series have ended."
                          : "All your series have ended.",
                    )
                  : EmptyContentState(
                      icon: Icons.search_off,
                      message: 'No series match "${_searchController.text}"',
                    ),
            )
          else ...[
            PinnedListHeader(
              child: ListHeader(
                count: series.length,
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
            SliverSpacedPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverGrid.builder(
                gridDelegate: _gridDelegate(
                  context,
                  series.map((item) => item.name),
                ),
                itemCount: series.length,
                itemBuilder: (context, index) => SeriesSubscriptionCard(
                  key: ValueKey(series[index].id),
                  series: series[index],
                  isEnded: shown[series[index].id]!.isEnded,
                ),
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
    );
  }
}

/// Covers two to a row, or more on a wide screen.
SliverGridDelegate _gridDelegate(BuildContext context, Iterable<String> names) {
  final gap = CoverCard.gapOf(context);
  final width =
      MediaQuery.sizeOf(context).width - 2 * AppSpacing.of(context).size(16);
  final columns = (width / 200).ceil().clamp(2, 6);
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: gap,
    crossAxisSpacing: gap,
    mainAxisExtent: CoverCard.heightFor(
      context,
      names: names,
      width: (width - gap * (columns - 1)) / columns,
    ),
  );
}

class _SubscriptionSkeletonContent extends StatelessWidget {
  const _SubscriptionSkeletonContent();

  @override
  Widget build(BuildContext context) => GridView.builder(
    physics: const NeverScrollableScrollPhysics(),
    padding: context.spaced(const EdgeInsets.fromLTRB(16, 108, 16, 0)),
    gridDelegate: _gridDelegate(context, const ["Series"]),
    itemCount: 6,
    itemBuilder: (_, _) => const SkeletonBox(borderRadius: AppRadius.coverCard),
  );
}
