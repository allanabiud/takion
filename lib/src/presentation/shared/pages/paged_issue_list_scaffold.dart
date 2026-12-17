import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_grid.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/features/releases/providers/publisher_groups_provider.dart";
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
    this.isFoc = false,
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

  /// Whether the week is that of the final order cutoffs, not of the store
  /// dates. Publishers are then looked up in the cutoffs of the week.
  final bool isFoc;

  @override
  ConsumerState<PagedIssueListScaffold> createState() =>
      _PagedIssueListScaffoldState();
}

class _PagedIssueListScaffoldState
    extends ConsumerState<PagedIssueListScaffold> {
  /// What is on screen, and the week it belongs to.
  ({DateTime week, List<IssueList> issues})? _shown;

  /// The last publishers found, shown while those of a changed list load if
  /// they name every series in it.
  SeriesPublishers? _publishers;
  bool _isForward = true;

  /// Publishers whose comics are folded away.
  final Set<String> _folded = {};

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

    final isGrouped = ref
        .watch(groupByPublisherProvider)
        .contains(widget.sortContext.storageKey);
    List<({String name, List<IssueList> items})>? groups;
    var isGrouping = false;
    if (isGrouped && shown != null && shown.issues.isNotEmpty) {
      final publishers = ref.watch(
        seriesPublishersProvider(
          seriesPublishersQuery(shown.week, [
            for (final issue in shown.issues) ?issue.series?.id,
          ], foc: widget.isFoc),
        ),
      );
      isGrouping = publishers.isLoading;
      final seriesIds = {for (final issue in shown.issues) ?issue.series?.id};
      final last = _publishers;
      // Until the publishers are known, the list stays as it is. Those that
      // could not be looked up are not put with the other publishers.
      final current = publishers.value;
      if (current != null) _publishers = current;
      if (current == null &&
          last != null &&
          last.isComplete &&
          seriesIds.every(last.publishers.containsKey)) {
        groups = groupByPublisher(
          shown.issues,
          seriesOf: (issue) => issue.series?.id,
          publishers: last.publishers,
        );
      } else if (current case final known?) {
        groups = groupByPublisher(
          shown.issues,
          seriesOf: (issue) => issue.series?.id,
          publishers: known.publishers,
          rest: known.isComplete ? otherPublishers : unknownPublishers,
        );
      } else if (publishers.hasError) {
        groups = groupByPublisher(
          shown.issues,
          seriesOf: (issue) => issue.series?.id,
          publishers: const {},
          rest: unknownPublishers,
        );
      }
    }
    final layoutKey = ListLayoutKeys.of(widget.sortContext);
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
        groups: groups,
        folded: _folded,
        onFold: (name) => setState(
          () =>
              _folded.contains(name) ? _folded.remove(name) : _folded.add(name),
        ),
        emptyIcon: widget.emptyIcon,
        emptyMessage: widget.emptyMessage,
        asCovers: ref.watch(listAsCoversProvider(layoutKey)),
        header: ListHeader(
          count: shown.issues.length,
          unit: "comic",
          sortLabel: isGrouped
              ? "${contentSortLabel(sortOption)} · Publisher"
              : contentSortLabel(sortOption),
          isSortActive: isGrouped,
          onSortTap: () => showSortBottomSheet(
            context,
            ref,
            widget.sortContext,
            contentSortLabel,
            title: "Sort and group",
            extra: _GroupSwitch(page: widget.sortContext),
          ),
          layoutKey: layoutKey,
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
          bottom: AppBarLoadingLine(
            isLoading: (isStale && shown != null) || isGrouping,
          ),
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
    required this.groups,
    required this.folded,
    required this.onFold,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.header,
    required this.asCovers,
    required this.onRefresh,
    required this.selected,
    required this.onToggle,
  });

  final List<IssueList> issues;
  final bool isStale;

  /// The issues by publisher, or null when they are not grouped.
  final List<({String name, List<IssueList> items})>? groups;
  final Set<String> folded;
  final ValueChanged<String> onFold;
  final IconData emptyIcon;
  final String emptyMessage;
  final Widget header;

  /// Whether the comics show as covers instead of rows.
  final bool asCovers;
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

  Widget _tile(IssueList issue, {required bool isFirst, required bool isLast}) {
    final selected = widget.selected;
    final id = issue.id;
    final isSelected = selected?.contains(id) ?? false;
    final toggle = selected == null || id == null
        ? null
        : () => widget.onToggle(id);
    return IssueListTile(
      key: ValueKey(id ?? issue.name),
      issue: issue,
      isFirst: isFirst,
      isLast: isLast,
      selected: isSelected,
      onTap: toggle,
      onLongPress: toggle,
      trailing: toggle == null ? null : SelectionMark(isSelected: isSelected),
    );
  }

  Widget _grid(List<IssueList> issues) {
    final selected = widget.selected;
    return SliverIssueGrid(
      issues: issues,
      isSelected: selected == null
          ? null
          : (issue) => selected.contains(issue.id),
      onTap: selected == null
          ? null
          : (issue) => switch (issue.id) {
              final id? => () => widget.onToggle(id),
              null => null,
            },
    );
  }

  Widget _list() {
    final issues = widget.issues;
    final groups = widget.groups;
    if (groups == null) {
      if (widget.asCovers) return _grid(issues);
      return SliverList.builder(
        itemCount: issues.length,
        itemBuilder: (context, index) => _tile(
          issues[index],
          isFirst: index == 0,
          isLast: index == issues.length - 1,
        ),
      );
    }

    Widget heading(int index, ({String name, List<IssueList> items}) group) =>
        _PublisherHeading(
          key: ValueKey("publisher-${group.name}"),
          name: group.name,
          count: group.items.length,
          isFolded: widget.folded.contains(group.name),
          isFirst: index == 0,
          onTap: () => widget.onFold(group.name),
        );

    // The heading of the publisher in view stays at the top until the next
    // one pushes it off, so its group can be folded from anywhere in it. A
    // floating heading came and went with small movements of the finger.
    return SliverMainAxisGroup(
      slivers: [
        for (final (index, group) in groups.indexed)
          SliverMainAxisGroup(
            key: ValueKey("group-${group.name}"),
            slivers: [
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: heading(index, group),
                ),
              ),
              if (widget.folded.contains(group.name))
                const SliverToBoxAdapter()
              else if (widget.asCovers)
                _grid(group.items)
              else
                SliverList.builder(
                  itemCount: group.items.length,
                  itemBuilder: (context, index) => _tile(
                    group.items[index],
                    isFirst: index == 0,
                    isLast: index == group.items.length - 1,
                  ),
                ),
            ],
          ),
      ],
    );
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
      body: ExpressiveRefreshIndicator(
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
              SliverStale(isStale: widget.isStale, sliver: _list()),
            const SliverDockSpace(),
          ],
        ),
      ),
    );
  }
}

/// Turns grouping by publisher on and off, in the sort sheet.
class _GroupSwitch extends ConsumerWidget {
  const _GroupSwitch({required this.page});

  final SortPreferenceContext page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGrouped = ref
        .watch(groupByPublisherProvider)
        .contains(page.storageKey);
    return SheetRows(
      children: [
        SettingsSwitchRow(
          icon: Icons.workspaces_outlined,
          title: "Group by publisher",
          subtitle: "Fold away the publishers you skip",
          value: isGrouped,
          onChanged: (_) =>
              ref.read(groupByPublisherProvider.notifier).toggle(page),
        ),
      ],
    );
  }
}

/// The heading of one publisher's comics, which folds them away.
class _PublisherHeading extends StatelessWidget {
  const _PublisherHeading({
    super.key,
    required this.name,
    required this.count,
    required this.isFolded,
    required this.isFirst,
    required this.onTap,
  });

  final String name;
  final int count;
  final bool isFolded;
  final bool isFirst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SpacedPadding(
      padding: EdgeInsets.fromLTRB(16, isFirst ? 0 : 16, 16, 8),
      child: Semantics(
        button: true,
        expanded: !isFolded,
        child: Material(
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadius.cover),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: SpacedPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                child: Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.cover),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        child: Text(
                          "$count",
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: isFolded ? -0.25 : 0,
                      duration: AppMotion.of(context, AppMotion.fadeDuration),
                      child: Icon(
                        Icons.expand_more,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
