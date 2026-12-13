import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/create_or_import_local_reading_list_sheet.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Adds comics, or series, to one or more of the user's own lists.
class AddToLocalReadingListBottomSheet extends ConsumerStatefulWidget {
  const AddToLocalReadingListBottomSheet({
    super.key,
    required this.ids,
    required this.isSeries,
  });

  final List<int> ids;
  final bool isSeries;

  static Future<void> show({
    required BuildContext context,
    required List<int> ids,
    required bool isSeries,
  }) {
    return TakionBottomSheet.show<void>(
      context: context,
      title: "Add to reading list",
      child: AddToLocalReadingListBottomSheet(ids: ids, isSeries: isSeries),
    );
  }

  @override
  ConsumerState<AddToLocalReadingListBottomSheet> createState() =>
      _AddToLocalReadingListBottomSheetState();
}

class _AddToLocalReadingListBottomSheetState
    extends ConsumerState<AddToLocalReadingListBottomSheet> {
  String _searchQuery = "";
  final Set<String> _selectedListIds = {};
  bool _isAdding = false;

  late final _items = [
    for (final id in widget.ids)
      LocalReadingListItem(
        targetId: "${widget.isSeries ? "series" : "issue"}-$id",
        isSeries: widget.isSeries,
        role: ItemRole.standard,
        isRead: false,
      ),
  ];
  late final _targetIds = {for (final item in _items) item.targetId};

  Future<void> _addItems() async {
    HapticFeedback.lightImpact();
    setState(() => _isAdding = true);
    try {
      final repository = ref.read(localReadingListRepositoryProvider);
      await ref.read(driftDatabaseProvider).transaction(() async {
        for (final listId in _selectedListIds) {
          await repository.addItemsToList(listId, _items);
        }
      });
      if (!mounted) return;
      final count = _selectedListIds.length;
      TakionAlerts.success(
        context,
        count == 1 ? "Added to 1 list" : "Added to $count lists",
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Failed to add to reading list",
      );
      setState(() => _isAdding = false);
    }
  }

  Future<void> _createList(ListContentType contentType) async {
    final list = await CreateOrImportLocalReadingListSheet.showCreateOnly(
      context,
      initialContentType: contentType,
    );
    if (list == null || !mounted || list.contentType != contentType) return;
    setState(() {
      _searchQuery = "";
      _selectedListIds.add(list.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final readingListsAsync = ref.watch(localReadingListsProvider);
    final contentType = widget.isSeries
        ? ListContentType.series
        : ListContentType.issue;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        readingListsAsync.when(
          loading: () =>
              const SizedBox(height: 200, child: Center(child: StarLoader())),
          error: (err, stack) => Text(
            TakionAlerts.cleanError(
              err,
              fallback: "Failed to add to reading list",
            ),
          ),
          data: (lists) {
            // Lists from Metron follow their source, so nothing is added there.
            final contentTypeLists = [
              for (final list in lists)
                if (list.contentType == contentType && !list.isMetronImported)
                  list,
            ];

            if (contentTypeLists.isEmpty) {
              return SpacedPadding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.list_alt_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const VGap(16),
                    Text(
                      "No lists of your own yet",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const VGap(8),
                    Text(
                      widget.isSeries
                          ? "Create one to collect series in."
                          : "Create one to collect comics in.",
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const VGap(24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _createList(contentType),
                        icon: const Icon(Icons.add),
                        label: const Text("Create reading list"),
                      ),
                    ),
                  ],
                ),
              );
            }

            final filteredLists = contentTypeLists
                .where(
                  (list) => list.title.toLowerCase().contains(
                    _searchQuery.toLowerCase(),
                  ),
                )
                .toList();

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    hintText: "Search reading lists",
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const VGap(16),
                if (filteredLists.isEmpty)
                  SpacedPadding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        "No matching lists found",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4,
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: filteredLists.length,
                    itemBuilder: (context, index) {
                      final list = filteredLists[index];
                      final isSelected = _selectedListIds.contains(list.id);
                      final inList = {
                        for (final item in list.items) item.targetId,
                      };
                      final alreadyExists = inList.containsAll(_targetIds);

                      return ReadingListCard(
                        list: list,
                        horizontalMargin: 0,
                        isFirst: index == 0,
                        isLast: index == filteredLists.length - 1,
                        alreadyExists: alreadyExists,
                        onTap: () {
                          if (alreadyExists) {
                            TakionAlerts.info(context, "Already in this list");
                            return;
                          }
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (isSelected) {
                              _selectedListIds.remove(list.id);
                            } else {
                              _selectedListIds.add(list.id);
                            }
                          });
                        },
                        isSelected: isSelected,
                      );
                    },
                  ),
                ),
                const VGap(16),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isAdding
                            ? null
                            : () => _createList(contentType),
                        icon: const Icon(Icons.add),
                        label: const Text("New list"),
                      ),
                    ),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isAdding || _selectedListIds.isEmpty
                            ? null
                            : _addItems,
                        child: _isAdding
                            ? const SizedBox.square(
                                dimension: 20,
                                child: StarLoader(),
                              )
                            : const Text("Add"),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
