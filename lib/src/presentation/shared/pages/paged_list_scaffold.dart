import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/expressive_refresh.dart";
import "package:takion/src/presentation/shared/widgets/floating_dock.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";
import "package:takion/src/presentation/shared/widgets/paging.dart";
import "package:takion/src/presentation/shared/widgets/scroll_to_top_fab.dart";

class PagedListScaffold extends StatefulWidget {
  const PagedListScaffold({
    super.key,
    required this.onRefresh,
    required this.currentPage,
    required this.totalPages,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    required this.itemCount,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
    this.isLoading = false,
  });

  final Future<void> Function() onRefresh;
  final int currentPage;
  final int totalPages;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;

  /// While another page loads over the one in view.
  final bool isLoading;

  @override
  State<PagedListScaffold> createState() => _PagedListScaffoldState();
}

class _PagedListScaffoldState extends State<PagedListScaffold> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _changePage(VoidCallback action) {
    action();
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = widget.itemCount == 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: ExpressiveRefreshIndicator(
        onRefresh: widget.onRefresh,
        child: isEmpty && widget.isLoading
            ? const RowsSkeleton()
            : CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyContentState(
                        icon: widget.emptyIcon,
                        message: widget.emptyMessage,
                      ),
                    )
                  else ...[
                    SliverStale(
                      isStale: widget.isLoading,
                      sliver: SliverList.builder(
                        itemCount: widget.itemCount,
                        itemBuilder: widget.itemBuilder,
                      ),
                    ),
                    const SliverDockSpace(),
                  ],
                ],
              ),
      ),
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      bottomNavigationBar: widget.totalPages > 1
          ? PageBar(
              currentPage: widget.currentPage,
              totalPages: widget.totalPages,
              isLoading: widget.isLoading,
              onPrevious: widget.hasPrevious
                  ? () => _changePage(widget.onPrevious)
                  : null,
              onNext: widget.hasNext ? () => _changePage(widget.onNext) : null,
            )
          : null,
    );
  }
}
