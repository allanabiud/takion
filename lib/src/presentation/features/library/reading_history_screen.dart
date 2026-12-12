import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/catalog/entities/issue_list.dart";
import "package:takion/src/domain/catalog/entities/series.dart";
import "package:takion/src/presentation/features/issues/issue_list_tile.dart";
import "package:takion/src/presentation/features/library/providers/reading_history_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/empty_content_state.dart";
import "package:takion/src/presentation/shared/widgets/section_header.dart";

enum HistoryFilter { day, week, month, year }

@RoutePage()
class ReadingHistoryScreen extends ConsumerStatefulWidget {
  const ReadingHistoryScreen({super.key});

  @override
  ConsumerState<ReadingHistoryScreen> createState() =>
      _ReadingHistoryScreenState();
}

class _ReadingHistoryScreenState extends ConsumerState<ReadingHistoryScreen> {
  HistoryFilter _filter = HistoryFilter.month;

  /// Null until the user changes it, while only the newest group is open.
  Set<String>? _expandedKeys;

  /// Open groups that have finished opening, which show all of their comics.
  final _openedKeys = <String>{};

  Map<String, List<ReadingHistoryEntry>> _groups = const {};
  (List<ReadingHistoryEntry>, HistoryFilter)? _groupedFrom;

  Map<String, List<ReadingHistoryEntry>> _groupEntries(
    List<ReadingHistoryEntry> entries,
  ) {
    if (_groupedFrom == (entries, _filter)) return _groups;
    final label = switch (_filter) {
      HistoryFilter.day => DateFormatter.comicDate,
      HistoryFilter.week => (DateTime date) {
        final monday = DateTime(
          date.year,
          date.month,
          date.day - date.weekday + 1,
        );
        return "Week of ${DateFormatter.comicDate(monday)}";
      },
      HistoryFilter.month => DateFormat.yMMMM().format,
      HistoryFilter.year => (DateTime date) => "${date.year}",
    };
    final groups = <String, List<ReadingHistoryEntry>>{};
    for (final entry in entries) {
      groups.putIfAbsent(label(entry.readAt), () => []).add(entry);
    }
    _groupedFrom = (entries, _filter);
    return _groups = groups;
  }

  Set<String> _expandedIn(Map<String, List<ReadingHistoryEntry>> groups) =>
      _expandedKeys ?? groups.keys.take(1).toSet();

  void _onFilterChanged(HistoryFilter newFilter) {
    if (_filter == newFilter) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filter = newFilter;
      _expandedKeys = null;
      _openedKeys.clear();
    });
  }

  void _toggleGroup(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      final expanded = _expandedKeys = {..._expandedIn(_groups)};
      if (!expanded.add(key)) {
        expanded.remove(key);
        _openedKeys.remove(key);
      }
    });
  }

  void _toggleAll({required bool expand}) {
    setState(() {
      _expandedKeys = expand ? _groups.keys.toSet() : {};
      if (!expand) _openedKeys.clear();
    });
  }

  void _onGroupOpened(String key) {
    if (!mounted || !_expandedIn(_groups).contains(key)) return;
    if (_openedKeys.add(key)) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(readingHistoryProvider);
    final entries = historyAsync.value ?? const <ReadingHistoryEntry>[];
    final groups = _groupEntries(entries);
    final expanded = _expandedIn(groups);
    final isAllExpanded = expanded.containsAll(groups.keys);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Reading History"),
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              icon: Icon(isAllExpanded ? Icons.unfold_less : Icons.unfold_more),
              tooltip: isAllExpanded ? "Collapse all" : "Expand all",
              onPressed: () => _toggleAll(expand: !isAllExpanded),
            ),
        ],
      ),
      body: historyAsync.when(
        loading: () => const AsyncStatePanel.loading(),
        error: (error, _) => AsyncStatePanel.error(
          errorMessage: TakionAlerts.cleanError(
            error,
            fallback: "Failed to load reading history",
          ),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return const EmptyContentState(
              icon: Icons.history_outlined,
              message: "No reading history recorded yet.",
            );
          }

          // Each group is one row with its first comics, which open and close
          // together. The others are rows of their own, so that a group of
          // hundreds is only built as it is scrolled.
          final rows = <({String key, int? index})>[
            for (final MapEntry(:key, :value) in groups.entries) ...[
              (key: key, index: null),
              if (expanded.contains(key) && _openedKeys.contains(key))
                for (var i = _HistoryGroup.animatedCount; i < value.length; i++)
                  (key: key, index: i),
            ],
          ];
          final rowIndexes = {
            for (final (i, row) in rows.indexed) ValueKey(row): i,
          };

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: HistoryFilter.values
                        .map(
                          (f) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                f.name[0].toUpperCase() + f.name.substring(1),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              selected: _filter == f,
                              onSelected: (_) => _onFilterChanged(f),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 32),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  findChildIndexCallback: (key) => rowIndexes[key],
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    final groupEntries = groups[row.key]!;
                    if (row.index case final index?) {
                      return _HistoryTile(
                        key: ValueKey(row),
                        entry: groupEntries[index],
                        isFirst: false,
                        isLast: index == groupEntries.length - 1,
                      );
                    }
                    return _HistoryGroup(
                      key: ValueKey(row),
                      title: row.key,
                      entries: groupEntries,
                      isExpanded: expanded.contains(row.key),
                      onToggle: () => _toggleGroup(row.key),
                      onOpened: () => _onGroupOpened(row.key),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A date's header and the first of its comics.
class _HistoryGroup extends StatefulWidget {
  const _HistoryGroup({
    super.key,
    required this.title,
    required this.entries,
    required this.isExpanded,
    required this.onToggle,
    required this.onOpened,
  });

  /// About a screenful, so that comics added once open appear out of view.
  static const animatedCount = 8;

  final String title;
  final List<ReadingHistoryEntry> entries;
  final bool isExpanded;
  final VoidCallback onToggle;

  /// Called when the comics have finished opening.
  final VoidCallback onOpened;

  @override
  State<_HistoryGroup> createState() => _HistoryGroupState();
}

class _HistoryGroupState extends State<_HistoryGroup>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    reverseDuration: const Duration(milliseconds: 220),
    value: widget.isExpanded ? 1 : 0,
  )..addStatusListener(_onStatusChanged);
  late final _size = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void initState() {
    super.initState();
    if (_controller.isCompleted) _reportOpened();
  }

  void _reportOpened() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.onOpened();
  });

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _reportOpened();
    // The comics are only built while any of them show.
    if (!status.isAnimating) setState(() {});
  }

  @override
  void didUpdateWidget(_HistoryGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded == oldWidget.isExpanded) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.isExpanded ? 1 : 0;
    } else if (widget.isExpanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: SectionHeader(
            title: widget.title,
            count: entries.length,
            isExpanded: widget.isExpanded,
            onViewAll: widget.onToggle,
          ),
        ),
        if (widget.isExpanded || !_controller.isDismissed)
          SizeTransition(
            sizeFactor: _size,
            alignment: Alignment.topCenter,
            child: FadeTransition(
              opacity: _size,
              child: Column(
                children: [
                  for (final (i, entry)
                      in entries.take(_HistoryGroup.animatedCount).indexed)
                    _HistoryTile(
                      key: ValueKey(entry.id),
                      entry: entry,
                      isFirst: i == 0,
                      isLast: i == entries.length - 1,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    super.key,
    required this.entry,
    required this.isFirst,
    required this.isLast,
  });

  final ReadingHistoryEntry entry;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IssueListTile(
      issue: IssueList(
        id: entry.issueId > 0 ? entry.issueId : null,
        name: entry.seriesName,
        number: entry.issueNumber,
        series: Series(
          id: entry.seriesId,
          name: entry.seriesName,
          volume: entry.seriesVolume,
          yearBegan: entry.seriesYearBegan,
        ),
        coverDate: entry.coverDate,
        storeDate: entry.storeDate,
        image: entry.imageUrl,
        modified: entry.readAt,
      ),
      horizontalPadding: 16,
      isFirst: isFirst,
      isLast: isLast,
      isCollected: entry.isCollected,
      isRead: true,
      allowRemoteHydration: false,
      rating: entry.rating,
      trailing: Text(
        DateFormatter.comicDate(entry.readAt),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
        ),
      ),
      onTap: entry.issueId > 0
          ? () => context.pushRoute(
              IssueDetailsRoute(
                issueId: entry.issueId,
                initialImageUrl: entry.imageUrl,
              ),
            )
          : null,
    );
  }
}
