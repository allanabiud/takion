import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/pagination.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A list from Metron, one page at a time, below a [header] that filters it.
class BrowsePagedListScreen<T> extends StatefulWidget {
  const BrowsePagedListScreen({
    super.key,
    required this.title,
    required this.pageAsync,
    required this.onRefresh,
    required this.onPage,
    required this.itemBuilder,
    required this.emptyMessage,
    required this.emptyIcon,
    this.skeleton = const RowsSkeleton(),
    required this.header,
  });

  final String title;
  final AsyncValue<CatalogPage<T>> pageAsync;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onPage;
  final Widget Function(BuildContext context, T item, int index, int total)
  itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;

  /// Stands in for the rows while the first page loads.
  final Widget skeleton;
  final Widget header;

  @override
  State<BrowsePagedListScreen<T>> createState() =>
      _BrowsePagedListScreenState<T>();
}

class _BrowsePagedListScreenState<T> extends State<BrowsePagedListScreen<T>> {
  /// Stays in view while the next page loads.
  CatalogPage<T>? _shown;
  int _pageSize = metronDefaultPageSize;

  @override
  void initState() {
    super.initState();
    _keep();
  }

  @override
  void didUpdateWidget(covariant BrowsePagedListScreen<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _keep();
  }

  void _keep() {
    final page = widget.pageAsync.value;
    if (page == null) return;
    _shown = page;
    // The last page does not tell how long a full one is.
    _pageSize = page.realPageSize ?? _pageSize;
  }

  Future<void> _refresh() async {
    try {
      await widget.onRefresh();
    } catch (error) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        error,
        userMessage: "Could not refresh the list",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageAsync = widget.pageAsync;
    final page = _shown;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        bottom: AppBarLoadingLine(
          isLoading: pageAsync.isLoading && page != null,
        ),
      ),
      body: Column(
        children: [
          widget.header,
          Expanded(
            child: switch (pageAsync) {
              AsyncError(:final error) when !pageAsync.isLoading =>
                AsyncStatePanel.fromFailure(
                  failure: ErrorMapper.fromException(error),
                  onRetry: _refresh,
                ),
              _ when page == null => widget.skeleton,
              _ => _buildList(page, isLoading: pageAsync.isLoading),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildList(CatalogPage<T> page, {required bool isLoading}) {
    final items = page.results;
    return PagedListScaffold(
      onRefresh: _refresh,
      currentPage: page.currentPage,
      totalPages: (page.count / _pageSize).ceil().clamp(page.currentPage, 9999),
      hasPrevious: page.hasPrevious,
      hasNext: page.hasNext,
      onPrevious: () => widget.onPage(page.currentPage - 1),
      onNext: () => widget.onPage(page.currentPage + 1),
      itemCount: items.length,
      isLoading: isLoading,
      itemBuilder: (context, index) =>
          widget.itemBuilder(context, items[index], index, items.length),
      emptyMessage: widget.emptyMessage,
      emptyIcon: widget.emptyIcon,
    );
  }
}
