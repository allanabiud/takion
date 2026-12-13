import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/search_utils.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/series/providers/all_series_issues_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_search_provider.dart";
import "package:takion/src/presentation/features/series/series_list_tile.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Finds series, or the comics of series, and adds the chosen ones to [list].
class AddLocalReadingListItemsBottomSheet extends ConsumerStatefulWidget {
  const AddLocalReadingListItemsBottomSheet({super.key, required this.list});

  final LocalReadingList list;

  static Future<void> show(BuildContext context, LocalReadingList list) =>
      TakionBottomSheet.show<void>(
        context: context,
        title: list.contentType == ListContentType.series
            ? "Add series"
            : "Add comics",
        child: AddLocalReadingListItemsBottomSheet(list: list),
      );

  @override
  ConsumerState<AddLocalReadingListItemsBottomSheet> createState() =>
      _AddLocalReadingListItemsBottomSheetState();
}

class _AddLocalReadingListItemsBottomSheetState
    extends ConsumerState<AddLocalReadingListItemsBottomSheet> {
  final _searchController = TextEditingController();

  /// Chosen so far, over several series, in the order they were chosen.
  final _picked = <String, LocalReadingListItem>{};
  late final _inList = {for (final item in widget.list.items) item.targetId};
  ItemRole _role = ItemRole.standard;
  bool _isAdding = false;

  /// The series whose comics are shown.
  SeriesList? _series;

  /// Where a range starts when another comic is held.
  int? _lastPicked;

  bool get _picksSeries => widget.list.contentType == ListContentType.series;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggle(LocalReadingListItem item) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.remove(item.targetId) == null) _picked[item.targetId] = item;
    });
  }

  void _pickAll(Iterable<IssueList> issues) {
    HapticFeedback.selectionClick();
    setState(() {
      for (final issue in issues) {
        final item = localReadingListItemFromIssueList(issue);
        if (!_inList.contains(item.targetId)) _picked[item.targetId] = item;
      }
    });
  }

  Future<void> _add() async {
    setState(() => _isAdding = true);
    try {
      final count = await ref
          .read(localReadingListRepositoryProvider)
          .addItemsToList(widget.list.id, [
            for (final item in _picked.values) item.copyWith(role: _role),
          ]);
      if (!mounted) return;
      TakionAlerts.success(
        context,
        "Added ${_count(count)} to ${widget.list.title}",
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not add to the list",
      );
      setState(() => _isAdding = false);
    }
  }

  String _count(int count) => switch ((_picksSeries, count)) {
    (true, _) => "$count series",
    (false, 1) => "1 comic",
    (false, _) => "$count comics",
  };

  @override
  Widget build(BuildContext context) {
    final series = _series;
    return PopScope(
      canPop: series == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _series = null);
      },
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: series == null ? _buildSearch() : _buildIssues(series),
            ),
            if (_picked.isNotEmpty) _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch() {
    final query = _searchController.text.trim();
    return Column(
      children: [
        TextField(
          controller: _searchController,
          autofocus: query.isEmpty,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: "Search series",
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const VGap(12),
        Expanded(
          child: query.isEmpty
              ? EmptyContentState(
                  icon: Icons.search,
                  message: _picksSeries
                      ? "Find the series you want in this list."
                      : "Find a series to pick its comics.",
                )
              : _buildResults(query),
        ),
      ],
    );
  }

  Widget _buildResults(String query) {
    return ref
        .watch(seriesSearchProvider(SearchArgs(query: query, page: 1)))
        .when(
          loading: () => const Center(child: StarLoader()),
          error: (error, _) => _message(
            TakionAlerts.cleanError(error, fallback: "Search failed"),
          ),
          data: (page) {
            if (page.results.isEmpty) {
              return _message('No series found for "$query"');
            }
            return ListView.builder(
              itemCount: page.results.length,
              itemBuilder: (context, index) {
                final series = page.results[index];
                final item = LocalReadingListItem(
                  targetId: "series-${series.id}",
                  isSeries: true,
                  role: _role,
                  isRead: false,
                  seriesName: series.name,
                  seriesVolume: series.volume,
                  seriesId: series.id,
                  yearBegan: series.yearBegan,
                );
                final isInList = _inList.contains(item.targetId);
                return SeriesListTile(
                  series: series,
                  horizontalPadding: 0,
                  isFirst: index == 0,
                  isLast: index == page.results.length - 1,
                  selected: _picked.containsKey(item.targetId),
                  trailing: _picksSeries
                      ? _mark(
                          isInList: isInList,
                          isPicked: _picked.containsKey(item.targetId),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    if (!_picksSeries) {
                      setState(() {
                        _series = series;
                        _lastPicked = null;
                      });
                    } else if (!isInList) {
                      _toggle(item);
                    }
                  },
                );
              },
            );
          },
        );
  }

  Widget _buildIssues(SeriesList series) {
    final theme = Theme.of(context);
    final issuesAsync = ref.watch(allSeriesIssuesProvider(series.id));
    final issues = issuesAsync.value ?? const <IssueList>[];
    final free = [
      for (final issue in issues)
        if (issue.id != null && !_inList.contains("issue-${issue.id}")) issue,
    ];
    final hasAll =
        free.isNotEmpty &&
        free.every((issue) => _picked.containsKey("issue-${issue.id}"));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: "Back to search",
              onPressed: () => setState(() => _series = null),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: Text(
                series.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (free.isNotEmpty)
              TextButton(
                onPressed: hasAll
                    ? () => setState(() {
                        for (final issue in free) {
                          _picked.remove("issue-${issue.id}");
                        }
                      })
                    : () => _pickAll(free),
                child: Text(hasAll ? "Clear" : "Select all"),
              ),
          ],
        ),
        if (free.length > 2)
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              "Tap one comic and hold another to select all between them",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        Expanded(
          child: issuesAsync.when(
            loading: () => const Center(child: StarLoader()),
            error: (error, _) => EmptyContentState(
              icon: Icons.cloud_off_outlined,
              message: TakionAlerts.cleanError(
                error,
                fallback: "Could not load the comics of this series",
              ),
              actionLabel: "Try again",
              onAction: () =>
                  ref.invalidate(allSeriesIssuesProvider(series.id)),
            ),
            data: (issues) => issues.isEmpty
                ? _message("This series has no comics yet")
                : ListView.builder(
                    itemCount: issues.length,
                    itemBuilder: (context, index) =>
                        _buildIssue(issues, index, series),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildIssue(List<IssueList> issues, int index, SeriesList series) {
    final issue = issues[index];
    final id = "issue-${issue.id}";
    final isInList = _inList.contains(id);
    final isPicked = _picked.containsKey(id);
    return IssueListTile(
      issue: issue,
      horizontalPadding: 0,
      isFirst: index == 0,
      isLast: index == issues.length - 1,
      showSeries: false,
      allowRemoteHydration: false,
      selected: isPicked,
      trailing: _mark(isInList: isInList, isPicked: isPicked),
      onTap: isInList || issue.id == null
          ? () {}
          : () {
              _lastPicked = index;
              _toggle(localReadingListItemFromIssueList(issue));
            },
      onLongPress: () {
        final from = _lastPicked ?? index;
        _pickAll(
          issues.sublist(
            from < index ? from : index,
            (from < index ? index : from) + 1,
          ),
        );
        _lastPicked = index;
      },
    );
  }

  Widget _mark({required bool isInList, required bool isPicked}) {
    final colors = Theme.of(context).colorScheme;
    return isInList
        ? Icon(
            Icons.playlist_add_check,
            color: colors.outline,
            semanticLabel: "In this list",
          )
        : isPicked
        ? Icon(
            Icons.check_circle,
            color: colors.onPrimaryContainer,
            semanticLabel: "Selected",
          )
        : Icon(Icons.circle_outlined, color: colors.outline);
  }

  Widget _message(String text) => Center(
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _buildFooter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VGap(12),
        ConnectedScrollGroup(
          padding: EdgeInsets.zero,
          offColor: SheetRows.color(context),
          buttons: [
            for (final role in ItemRole.values)
              ConnectedButton(value: role, label: RoleBadge.label(role)),
          ],
          selected: _role,
          onSelected: (role) => setState(() => _role = role),
        ),
        const VGap(12),
        FilledButton(
          onPressed: _isAdding ? null : _add,
          child: _isAdding
              ? const SizedBox.square(dimension: 20, child: StarLoader())
              : Text("Add ${_count(_picked.length)}"),
        ),
      ],
    );
  }
}
