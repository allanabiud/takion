import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/selected_week_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A list of one week's issues, with a week picker and a way to change several
/// issues at once.
///
/// The last week stays in view while the next one loads, and the new one then
/// slides in from the side the user is moving to.
class PagedIssueListScaffold extends ConsumerStatefulWidget {
  const PagedIssueListScaffold({
    super.key,
    required this.title,
    required this.issuesAsync,
    required this.sortContext,
    required this.emptyMessage,
    required this.onRefresh,
    this.emptyIcon = Icons.inbox_outlined,
    this.where,
    this.onSkip,
  });

  final String title;
  final AsyncValue<List<IssueList>> issuesAsync;
  final SortPreferenceContext sortContext;
  final String emptyMessage;
  final IconData emptyIcon;

  /// Which of the week's issues belong in this list.
  final bool Function(IssueList issue)? where;
  final Future<void> Function() onRefresh;

  /// Takes issues off the user's pulls. Returns false if it failed.
  final Future<bool> Function(List<IssueList> issues)? onSkip;

  @override
  ConsumerState<PagedIssueListScaffold> createState() =>
      _PagedIssueListScaffoldState();
}

class _PagedIssueListScaffoldState
    extends ConsumerState<PagedIssueListScaffold> {
  /// What is on screen, and the week it belongs to.
  ({DateTime week, List<IssueList> issues})? _shown;
  bool _isForward = true;

  /// The selected issue IDs, or null when not selecting.
  Set<int>? _selected;
  bool _isApplying = false;

  void _stopSelecting() => setState(() => _selected = null);

  void _toggle(int id) {
    HapticFeedback.selectionClick();
    final selected = {...?_selected};
    if (!selected.add(id)) selected.remove(id);
    setState(() => _selected = selected);
  }

  Future<void> _apply(
    Future<bool> Function(List<IssueList> issues) action,
  ) async {
    final issues = [
      for (final issue in _shown?.issues ?? const <IssueList>[])
        if (_selected?.contains(issue.id) ?? false) issue,
    ];
    if (issues.isEmpty || _isApplying) return;
    setState(() => _isApplying = true);
    final succeeded = await action(issues);
    if (!mounted) return;
    setState(() {
      _isApplying = false;
      if (succeeded) _selected = null;
    });
  }

  Future<void> _applyToAll(IssueBulkAction action) => _apply(
    (issues) => applyToIssues(
      context: context,
      ref: ref,
      issues: issues,
      action: action,
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedWeekProvider, (_, _) {
      if (_selected != null) _stopSelecting();
    });
    final week = weekStart(ref.watch(selectedWeekProvider));
    final sortOption = ref.watch(
      sortPreferenceForContextProvider(widget.sortContext),
    );

    final async = widget.issuesAsync;
    if (async.value case final issues?) {
      final where = widget.where;
      final previous = _shown?.week;
      if (previous != null && previous != week) {
        _isForward = week.isAfter(previous);
      }
      _shown = (
        week: week,
        issues: sortIssues(
          where == null ? issues : issues.where(where).toList(),
          sortOption,
        ),
      );
    }
    final shown = _shown;
    final isStale = async.isLoading && !async.hasValue;
    final selected = _selected;
    final selectable = {
      for (final issue in shown?.issues ?? const <IssueList>[]) ?issue.id,
    };

    final Widget content;
    if (async.hasError && !async.hasValue) {
      content = AsyncStatePanel.fromFailure(
        key: const ValueKey("error"),
        failure: ErrorMapper.fromException(async.error!),
        onRetry: widget.onRefresh,
      );
    } else if (shown == null) {
      content = const RowsSkeleton(key: ValueKey("loading"));
    } else {
      content = _WeekList(
        key: ValueKey(shown.week),
        issues: shown.issues,
        isStale: isStale,
        emptyIcon: widget.emptyIcon,
        emptyMessage: widget.emptyMessage,
        header: ListHeader(
          count: shown.issues.length,
          unit: "comic",
          sortLabel: contentSortLabel(sortOption),
          onSortTap: () => showSortBottomSheet(
            context,
            ref,
            widget.sortContext,
            contentSortLabel,
          ),
        ),
        onRefresh: widget.onRefresh,
        selected: selected,
        onToggle: _toggle,
      );
    }

    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopSelecting();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: selected == null
              ? null
              : IconButton(
                  tooltip: "Stop selecting",
                  icon: const Icon(Icons.close),
                  onPressed: _stopSelecting,
                ),
          title: Text(
            selected == null ? widget.title : "${selected.length} selected",
          ),
          actions: [
            if (selected == null)
              IconButton(
                tooltip: "Select comics",
                icon: const Icon(Icons.checklist),
                onPressed: selectable.isEmpty || isStale
                    ? null
                    : () => setState(() => _selected = {}),
              )
            else
              TextButton(
                onPressed: () => setState(
                  () => _selected = selected.length == selectable.length
                      ? {}
                      : selectable,
                ),
                child: Text(
                  selected.length == selectable.length
                      ? "Select none"
                      : "Select all",
                ),
              ),
            const SizedBox(width: 4),
          ],
          bottom: AppBarLoadingLine(isLoading: isStale && shown != null),
        ),
        extendBody: true,
        bottomNavigationBar: AnimatedSize(
          duration: AppMotion.of(context, AppMotion.standardDuration),
          curve: AppMotion.standard,
          alignment: Alignment.topCenter,
          child: selected == null
              ? const SizedBox(width: double.infinity)
              : SelectionToolbar(
                  isEnabled: selected.isNotEmpty,
                  isBusy: _isApplying,
                  actions: [
                    (
                      icon: Icons.inventory_2,
                      label: "Collect",
                      onTap: () => _applyToAll(IssueBulkAction.collect),
                    ),
                    (
                      icon: Icons.check_circle,
                      label: "Read",
                      onTap: () => _applyToAll(IssueBulkAction.read),
                    ),
                    if (widget.onSkip case final onSkip?)
                      (
                        icon: Icons.close,
                        label: "Skip",
                        onTap: () => _apply(onSkip),
                      ),
                  ],
                ),
        ),
        body: Column(
          children: [
            const WeekPickerBar(),
            Expanded(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: AppMotion.of(context, AppMotion.standardDuration),
                  switchInCurve: AppMotion.standard,
                  switchOutCurve: AppMotion.standard.flipped,
                  transitionBuilder: (child, animation) {
                    final isNew = child.key == content.key;
                    final side = _isForward == isNew ? 0.3 : -0.3;
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(
                          begin: Offset(side, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: content,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekList extends StatefulWidget {
  const _WeekList({
    super.key,
    required this.issues,
    required this.isStale,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.header,
    required this.onRefresh,
    required this.selected,
    required this.onToggle,
  });

  final List<IssueList> issues;
  final bool isStale;
  final IconData emptyIcon;
  final String emptyMessage;
  final Widget header;
  final Future<void> Function() onRefresh;
  final Set<int>? selected;
  final ValueChanged<int> onToggle;

  @override
  State<_WeekList> createState() => _WeekListState();
}

class _WeekListState extends State<_WeekList> {
  // Two weeks are on screen during a slide, so each has its own.
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final issues = widget.issues;
    final selected = widget.selected;
    return Scaffold(
      backgroundColor: Colors.transparent,
      // The selection bar takes its place.
      floatingActionButton: selected == null
          ? ScrollToTopFab(controller: _controller)
          : null,
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            PinnedListHeader(child: widget.header),
            if (issues.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyContentState(
                  icon: widget.emptyIcon,
                  message: widget.emptyMessage,
                ),
              )
            else
              SliverStale(
                isStale: widget.isStale,
                sliver: SliverList.builder(
                  itemCount: issues.length,
                  itemBuilder: (context, index) {
                    final issue = issues[index];
                    final id = issue.id;
                    final isSelected = selected?.contains(id) ?? false;
                    final toggle = selected == null || id == null
                        ? null
                        : () => widget.onToggle(id);
                    return IssueListTile(
                      key: ValueKey(id ?? issue.name),
                      issue: issue,
                      isFirst: index == 0,
                      isLast: index == issues.length - 1,
                      selected: isSelected,
                      onTap: toggle,
                      onLongPress: toggle,
                      trailing: toggle == null
                          ? null
                          : SelectionMark(isSelected: isSelected),
                    );
                  },
                ),
              ),
            const SliverDockSpace(),
          ],
        ),
      ),
    );
  }
}
