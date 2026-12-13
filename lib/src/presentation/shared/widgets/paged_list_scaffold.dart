import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/floating_dock.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";
import "package:takion/src/presentation/shared/widgets/paging.dart";
import "package:takion/src/presentation/shared/widgets/pinned_list_header.dart";
import "package:takion/src/presentation/shared/widgets/scroll_to_top_fab.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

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
    this.header,
    this.isLoading = false,
    this.skeleton,
    this.gridDelegate,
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
  final Widget? header;
  final bool isLoading;
  final Widget? skeleton;

  /// Set for a grid instead of rows.
  final SliverGridDelegate? gridDelegate;

  @override
  State<PagedListScaffold> createState() => _PagedListScaffoldState();
}

class _PagedListScaffoldState extends State<PagedListScaffold> {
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

  void _changePage(VoidCallback action) {
    action();
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPagination = widget.totalPages > 1;
    final showInlineLoading = widget.isLoading && widget.itemCount > 0;

    final body = RefreshIndicator(
      onRefresh: widget.onRefresh,
      child:
          (widget.isLoading && widget.itemCount == 0 && widget.skeleton != null)
          ? widget.skeleton!
          : (widget.itemCount == 0 && !widget.isLoading)
          ? _EmptyState(
              header: widget.header,
              emptyIcon: widget.emptyIcon,
              emptyMessage: widget.emptyMessage,
            )
          : (widget.isLoading && widget.itemCount == 0)
          ? _LoadingEmptyState(header: widget.header)
          : _buildScrollableContent(
              context,
              showInlineLoading: showInlineLoading,
            ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: body,
      floatingActionButton: ScrollToTopFab(controller: _scrollController),
      extendBody: true,
      bottomNavigationBar: hasPagination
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

  Widget _buildScrollableContent(
    BuildContext context, {
    required bool showInlineLoading,
  }) {
    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (widget.header case final header?) PinnedListHeader(child: header),
        SliverStale(
          isStale: showInlineLoading,
          sliver: switch (widget.gridDelegate) {
            final gridDelegate? => SliverSpacedPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemCount: widget.itemCount,
                itemBuilder: widget.itemBuilder,
              ),
            ),
            null => SliverList.builder(
              itemCount: widget.itemCount,
              itemBuilder: widget.itemBuilder,
            ),
          },
        ),
        const SliverDockSpace(),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    this.header,
    required this.emptyIcon,
    required this.emptyMessage,
  });

  final Widget? header;
  final IconData emptyIcon;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (header != null)
          SliverToBoxAdapter(
            child: SpacedPadding(
              padding: const EdgeInsets.only(top: 12),
              child: header,
            ),
          ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: SpacedPadding(
            padding: const EdgeInsets.only(bottom: 12),
            child: EmptyContentState(icon: emptyIcon, message: emptyMessage),
          ),
        ),
      ],
    );
  }
}

class _LoadingEmptyState extends StatelessWidget {
  const _LoadingEmptyState({this.header});

  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (header != null)
          SliverToBoxAdapter(
            child: SpacedPadding(
              padding: const EdgeInsets.only(top: 12),
              child: header,
            ),
          ),
        const SliverFillRemaining(
          hasScrollBody: false,
          child: SpacedPadding(
            padding: EdgeInsets.only(bottom: 12),
            child: Center(
              child: SizedBox(width: 28, height: 28, child: StarLoader()),
            ),
          ),
        ),
      ],
    );
  }
}
