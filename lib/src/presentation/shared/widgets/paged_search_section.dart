import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/presentation/providers/list_layout_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class PagedSearchSection<T> extends ConsumerStatefulWidget {
  const PagedSearchSection({
    super.key,
    required this.items,
    required this.totalCount,
    required this.totalPages,
    required this.currentPage,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPreviousPage,
    required this.onNextPage,
    required this.sortOption,
    required this.sortContext,
    required this.sortLabelFn,
    required this.onRefresh,
    required this.isLoading,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.itemBuilder,
    this.leading = const [],
    this.gridBuilder,
  });

  final List<T> items;
  final int totalCount;
  final int currentPage;
  final int totalPages;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;
  final ContentSortOption sortOption;
  final SortPreferenceContext sortContext;
  final String Function(ContentSortOption) sortLabelFn;
  final Future<void> Function() onRefresh;

  /// Shown above the results.
  final List<Widget> leading;
  final bool isLoading;
  final IconData emptyIcon;
  final String emptyMessage;
  final Widget Function(
    BuildContext,
    int index,
    T item,
    bool isFirst,
    bool isLast,
  )
  itemBuilder;

  /// The results as covers, which adds the button to switch to them.
  final Widget Function(List<T> items)? gridBuilder;

  @override
  ConsumerState<PagedSearchSection<T>> createState() =>
      _PagedSearchSectionState<T>();
}

class _PagedSearchSectionState<T> extends ConsumerState<PagedSearchSection<T>> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasPagination = widget.totalPages > 1;
    final gridBuilder = widget.gridBuilder;
    final layoutKey = gridBuilder == null
        ? null
        : ListLayoutKeys.of(widget.sortContext);
    final asCovers =
        layoutKey != null && ref.watch(listAsCoversProvider(layoutKey));

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: widget.items.isEmpty && !widget.isLoading
              ? ExpressiveRefreshIndicator(
                  onRefresh: widget.onRefresh,
                  child: CustomScrollView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      ...widget.leading,
                      PinnedListHeader(
                        child: ListHeader(
                          count: widget.totalCount,
                          unit: "result",
                          sortLabel: widget.sortLabelFn(widget.sortOption),
                          onSortTap: () => showSortBottomSheet(
                            context,
                            ref,
                            widget.sortContext,
                            widget.sortLabelFn,
                          ),
                          layoutKey: layoutKey,
                        ),
                      ),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: SpacedPadding(
                          padding: context.spaced(
                            const EdgeInsets.only(bottom: 12),
                          ),
                          child: EmptyContentState(
                            icon: widget.emptyIcon,
                            message: widget.emptyMessage,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : ExpressiveRefreshIndicator(
                  onRefresh: widget.onRefresh,
                  child: CustomScrollView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      ...widget.leading,
                      PinnedListHeader(
                        child: ListHeader(
                          count: widget.totalCount,
                          unit: "result",
                          sortLabel: widget.sortLabelFn(widget.sortOption),
                          onSortTap: widget.isLoading
                              ? null
                              : () => showSortBottomSheet(
                                  context,
                                  ref,
                                  widget.sortContext,
                                  widget.sortLabelFn,
                                ),
                          layoutKey: layoutKey,
                        ),
                      ),
                      SliverStale(
                        isStale: widget.isLoading,
                        sliver: gridBuilder != null && asCovers
                            ? gridBuilder(widget.items)
                            : SliverList.builder(
                                itemCount: widget.items.length,
                                itemBuilder: (context, index) =>
                                    widget.itemBuilder(
                                      context,
                                      index,
                                      widget.items[index],
                                      index == 0,
                                      index == widget.items.length - 1,
                                    ),
                              ),
                      ),
                      const SliverDockSpace(),
                    ],
                  ),
                ),
        ),
      ],
    );

    void changePage(VoidCallback? action) {
      action?.call();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }

    return Scaffold(
      body: body,
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      extendBody: true,
      bottomNavigationBar: hasPagination
          ? PageBar(
              currentPage: widget.currentPage,
              totalPages: widget.totalPages,
              isLoading: widget.isLoading,
              onPrevious: widget.hasPrevious
                  ? () => changePage(widget.onPreviousPage)
                  : null,
              onNext: widget.hasNext
                  ? () => changePage(widget.onNextPage)
                  : null,
            )
          : null,
    );
  }
}
