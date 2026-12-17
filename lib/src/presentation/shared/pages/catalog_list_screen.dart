import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A list that Metron sends in pages, with sorting and pull to refresh.
class CatalogListScreen<T> extends ConsumerStatefulWidget {
  const CatalogListScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.watchPage,
    required this.refresh,
    required this.sortContext,
    required this.sortItems,
    required this.tileBuilder,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.unit,
    this.pluralUnit,
    this.gridBuilder,
  });

  final String title;
  final String subtitle;
  final AsyncValue<CatalogPage<T>> Function(WidgetRef ref, int page) watchPage;
  final Future<void> Function(WidgetRef ref, int page) refresh;
  final SortPreferenceContext sortContext;
  final List<T> Function(List<T> items, ContentSortOption option) sortItems;
  final Widget Function(T item, {required bool isFirst, required bool isLast})
  tileBuilder;
  final String emptyMessage;
  final IconData emptyIcon;
  final String unit;
  final String? pluralUnit;

  /// The items as covers, which adds the button to switch to them.
  final Widget Function(List<T> items)? gridBuilder;

  @override
  ConsumerState<CatalogListScreen<T>> createState() =>
      _CatalogListScreenState<T>();
}

class _CatalogListScreenState<T> extends ConsumerState<CatalogListScreen<T>> {
  final _scrollController = ScrollController();
  final _overlapHandle = SliverOverlapAbsorberHandle();
  int _page = 1;

  /// The page shown last, kept in view while the next one loads.
  CatalogPage<T>? _lastPage;

  @override
  void dispose() {
    _scrollController.dispose();
    _overlapHandle.dispose();
    super.dispose();
  }

  void _changePage(int page) {
    setState(() => _page = page);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _refresh() async {
    try {
      await widget.refresh(ref, _page);
    } catch (error) {
      if (!mounted) return;
      TakionAlerts.safeError(context, error, userMessage: "Refresh failed");
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortProvider = sortPreferenceForContextProvider(widget.sortContext);
    ref.listen(sortProvider, (previous, next) {
      if (previous != null && previous != next) _changePage(1);
    });
    final sortOption = ref.watch(sortProvider);
    final pageAsync = widget.watchPage(ref, _page);
    final isLoading = pageAsync.isLoading;
    final page = _lastPage = pageAsync.value ?? _lastPage;

    final pageSize = page?.realPageSize ?? metronDefaultPageSize;
    final totalPages = page == null || pageSize <= 0
        ? 1
        : (page.count / pageSize).ceil();

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title),
            if (widget.subtitle.isNotEmpty)
              Text(
                widget.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        bottom: AppBarLoadingLine(isLoading: isLoading && page != null),
      ),
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: pageAsync.hasError && !isLoading && !pageAsync.hasValue
            ? AsyncStatePanel.fromFailure(
                failure: ErrorMapper.fromException(pageAsync.error!),
                onRetry: () => unawaited(_refresh()),
              )
            : page == null
            ? const RowsSkeleton()
            : _buildList(page, sortOption, isLoading: isLoading),
      ),
      extendBody: true,
      bottomNavigationBar: totalPages > 1
          ? PageBar(
              currentPage: _page,
              totalPages: totalPages,
              isLoading: isLoading,
              onPrevious: _page > 1 ? () => _changePage(_page - 1) : null,
              onNext: _page < totalPages ? () => _changePage(_page + 1) : null,
            )
          : null,
    );
  }

  Widget _buildList(
    CatalogPage<T> page,
    ContentSortOption sortOption, {
    required bool isLoading,
  }) {
    final results = widget.sortItems(page.results, sortOption);
    final gridBuilder = widget.gridBuilder;
    final layoutKey = ListLayoutKeys.of(widget.sortContext);
    final asCovers = ref.watch(listAsCoversProvider(layoutKey));
    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverOverlapAbsorber(
          handle: _overlapHandle,
          sliver: PinnedListHeader(
            child: ListHeader(
              count: page.count,
              unit: widget.unit,
              pluralUnit: widget.pluralUnit,
              padding: context.spaced(
                const EdgeInsets.symmetric(horizontal: 16),
              ),
              enabled: !isLoading,
              sortLabel: contentSortLabel(sortOption),
              onSortTap: () => showSortBottomSheet(
                context,
                ref,
                widget.sortContext,
                contentSortLabel,
              ),
              layoutKey: gridBuilder == null ? null : layoutKey,
            ),
          ),
        ),
        SliverOverlapInjector(handle: _overlapHandle),
        if (results.isEmpty && !isLoading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyContentState(
              icon: widget.emptyIcon,
              message: widget.emptyMessage,
            ),
          )
        else
          SliverStale(
            isStale: isLoading,
            sliver: gridBuilder != null && asCovers
                ? gridBuilder(results)
                : SliverList.builder(
                    itemCount: results.length,
                    itemBuilder: (context, index) => widget.tileBuilder(
                      results[index],
                      isFirst: index == 0,
                      isLast: index == results.length - 1,
                    ),
                  ),
          ),
        const SliverDockSpace(),
      ],
    );
  }
}
