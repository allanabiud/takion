import "dart:ui";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_event_names.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_grid_item.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_timeline_tile.dart";
import "package:takion/src/presentation/features/series/providers/all_series_issues_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class LocalReadingListEditScreen extends ConsumerStatefulWidget {
  final String listId;

  const LocalReadingListEditScreen({
    super.key,
    @PathParam("listId") required this.listId,
  });

  @override
  ConsumerState<LocalReadingListEditScreen> createState() =>
      _LocalReadingListEditScreenState();
}

class _LocalReadingListEditScreenState
    extends ConsumerState<LocalReadingListEditScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;

  /// The list as it is stored, and null until it is loaded.
  LocalReadingList? _stored;
  Object? _loadError;
  List<LocalReadingListItem> _items = [];
  bool _isOrdered = true;
  final Set<String> _selectedIds = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final list = await ref
          .read(localReadingListRepositoryProvider)
          .getListById(widget.listId);
      if (!mounted) return;
      if (list == null) throw StateError("This reading list is gone");
      setState(() {
        _stored = list;
        _titleController.text = list.title;
        _descriptionController.text = list.description;
        _isOrdered = list.isOrdered;
        _items = [...list.items];
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  LocalReadingList _edited(LocalReadingList stored) => stored.copyWith(
    title: _titleController.text.trim(),
    description: _descriptionController.text.trim(),
    isOrdered: _isOrdered,
    items: _items,
  );

  bool get _hasChanges {
    final stored = _stored;
    return stored != null && _edited(stored) != stored;
  }

  Future<void> _save() async {
    final stored = _stored;
    if (stored == null || _isSaving) return;
    final edited = _edited(stored);
    if (edited.title.isEmpty) {
      TakionAlerts.info(context, "Give the list a title");
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref.read(localReadingListsProvider.notifier).updateList(edited);
      if (!mounted) return;
      TakionAlerts.success(context, "Changes saved");
      context.router.pop();
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not save the changes",
      );
      setState(() => _isSaving = false);
    }
  }

  Future<void> _leave() async {
    if (_selectedIds.isNotEmpty) {
      setState(_selectedIds.clear);
      return;
    }
    if (_isSaving) return;
    if (!_hasChanges) {
      context.router.pop();
      return;
    }
    final discards = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Discard changes?"),
        content: const Text("What you changed in this list is not saved yet."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Keep editing"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Discard"),
          ),
        ],
      ),
    );
    if ((discards ?? false) && mounted) context.router.pop();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) _selectedIds.add(id);
    });
  }

  /// Nothing is lost before the list is saved, so this does not ask first.
  void _remove(Set<String> ids) {
    final before = _items;
    final removed = ids.length;
    setState(() {
      _items = [
        for (final item in _items)
          if (!ids.contains(item.targetId)) item,
      ];
      _selectedIds.clear();
    });
    TakionAlerts.infoWithUndo(
      context,
      removed == 1 ? "Removed from the list" : "Removed $removed from the list",
      actionLabel: "Undo",
      onUndo: () {
        if (mounted) setState(() => _items = before);
      },
    );
  }

  Future<void> _markSelectedRead() async {
    final selected = [
      for (final item in _items)
        if (_selectedIds.contains(item.targetId)) item,
    ];
    setState(() => _isSaving = true);
    try {
      final catalog = ref.read(catalogRepositoryProvider);
      final issues = <IssueList>[];
      for (final item in selected) {
        if (item.isSeries) {
          issues.addAll(await catalog.getAllSeriesIssues(item.metronId));
        } else {
          final seriesId =
              item.seriesId ??
              (await storedIssueNames(
                ref.read(driftDatabaseProvider),
                item.metronId,
              )).seriesId;
          if (seriesId == null) continue;
          issues.add(
            IssueList(
              id: item.metronId,
              name: item.seriesName ?? "",
              number: item.issueNumber ?? "",
              series: Series(
                id: seriesId,
                name: item.seriesName ?? "",
                volume: item.seriesVolume,
                yearBegan: item.yearBegan,
              ),
              coverDate: item.coverDate,
              storeDate: item.storeDate,
              image: null,
              modified: null,
            ),
          );
        }
      }
      if (!mounted) return;
      await applyToIssues(
        context: context,
        ref: ref,
        issues: issues,
        action: IssueBulkAction.read,
      );
      if (mounted) setState(_selectedIds.clear);
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not mark them as read",
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _changeSelectedRole(ItemRole role) {
    setState(() {
      _items = [
        for (final item in _items)
          _selectedIds.contains(item.targetId)
              ? item.copyWith(role: role)
              : item,
      ];
      _selectedIds.clear();
    });
  }

  void _showBulkActions(BuildContext context) {
    TakionBottomSheet.show(
      context: context,
      title: "${_selectedIds.length} selected",
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetRows(
            children: [
              SettingsRow(
                icon: Icons.check_circle_outline,
                title: "Mark as read",
                onTap: () {
                  Navigator.pop(context);
                  _markSelectedRead();
                },
              ),
            ],
          ),
          const VGap(12),
          SpacedPadding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Change role",
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          ChoiceRows<ItemRole>(
            choices: [
              for (final role in ItemRole.values)
                (value: role, label: RoleBadge.label(role), icon: null),
            ],
            selected: const {},
            onSelected: (role) {
              Navigator.pop(context);
              _changeSelectedRole(role);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEditHeader() {
    return SpacedPadding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: "Title"),
          ),
          const VGap(12),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(labelText: "Description"),
            textCapitalization: TextCapitalization.sentences,
            maxLines: 5,
            minLines: 1,
          ),
          const VGap(12),
          SheetRows(
            children: [
              SettingsSwitchRow(
                icon: Icons.format_list_numbered,
                title: "Read in order",
                subtitle: "Numbers the comics and keeps your place",
                value: _isOrdered,
                onChanged: (value) => setState(() => _isOrdered = value),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_stored == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Edit list")),
        body: _loadError == null
            ? const Center(child: StarLoader())
            : AsyncStatePanel.error(
                errorMessage: TakionAlerts.cleanError(
                  _loadError,
                  fallback: "Could not load the reading list",
                ),
                onRetry: _load,
              ),
      );
    }

    final hasSelection = _selectedIds.isNotEmpty;
    final hasAll = _selectedIds.length == _items.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: hasSelection ? "Clear selection" : "Back",
            icon: Icon(hasSelection ? Icons.close : Icons.arrow_back_rounded),
            onPressed: _leave,
          ),
          title: Text(
            hasSelection ? "${_selectedIds.length} selected" : "Edit list",
          ),
          actions: [
            if (hasSelection)
              TextButton(
                onPressed: () => setState(() {
                  if (hasAll) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.addAll(_items.map((item) => item.targetId));
                  }
                }),
                child: Text(hasAll ? "Select none" : "Select all"),
              )
            else
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox.square(dimension: 20, child: StarLoader())
                    : const Text("Save"),
              ),
            const SizedBox(width: 12),
          ],
        ),
        body: _isOrdered ? _buildOrderedBody() : _buildUnorderedBody(),
        extendBody: true,
        bottomNavigationBar: hasSelection
            ? SelectionToolbar(
                isEnabled: true,
                isBusy: _isSaving,
                actions: [
                  (
                    icon: Icons.delete_outline,
                    label: "Remove",
                    onTap: () => _remove({..._selectedIds}),
                  ),
                  (
                    icon: Icons.edit_outlined,
                    label: "Change",
                    onTap: () => _showBulkActions(context),
                  ),
                ],
              )
            : null,
      ),
    );
  }

  Widget _buildOrderedBody() {
    final items = _items;
    return Builder(
      builder: (context) => ReorderableListView.builder(
        padding: EdgeInsets.only(bottom: FloatingDock.bottomSpace(context)),
        header: _buildEditHeader(),
        itemCount: items.length,
        buildDefaultDragHandles: false,
        proxyDecorator: (Widget child, int index, Animation<double> animation) {
          return AnimatedBuilder(
            animation: animation,
            builder: (BuildContext context, Widget? child) {
              final double animValue = Curves.easeInOut.transform(
                animation.value,
              );
              final double elevation = lerpDouble(0, 8, animValue)!;
              final theme = Theme.of(context);
              return Theme(
                data: theme.copyWith(
                  colorScheme: theme.colorScheme.copyWith(
                    surfaceContainer: theme.colorScheme.primaryContainer,
                  ),
                ),
                child: Material(
                  elevation: elevation,
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.cover),
                  child: child,
                ),
              );
            },
            child: child,
          );
        },
        onReorderItem: (oldIndex, newIndex) {
          setState(() {
            final moved = [..._items];
            moved.insert(newIndex, moved.removeAt(oldIndex));
            _items = moved;
          });
        },
        itemBuilder: (context, index) {
          final item = items[index];
          final isSelected = _selectedIds.contains(item.targetId);
          return ReadingListEditRow(
            key: ValueKey(item.targetId),
            item: item,
            index: index,
            count: items.length,
            isSelected: isSelected,
            onSelected: () => _toggleSelection(item.targetId),
            onRemove: () => _remove({item.targetId}),
          );
        },
      ),
    );
  }

  Widget _buildUnorderedBody() {
    final items = _items;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _buildEditHeader()),
        if (items.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text("This reading list is empty.")),
          )
        else
          SliverSpacedPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid(
              gridDelegate: ReadingListGridItem.gridDelegate(context),
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = items[index];
                final isSelected = _selectedIds.contains(item.targetId);
                return ReadingListGridItem(
                  item: item,
                  onTap: () => _toggleSelection(item.targetId),
                  isSelected: isSelected,
                );
              }, childCount: items.length),
            ),
          ),
        const SliverDockSpace(),
      ],
    );
  }
}
