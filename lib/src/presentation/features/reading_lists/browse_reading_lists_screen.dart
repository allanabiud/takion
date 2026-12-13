import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_card.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class BrowseReadingListsScreen extends ConsumerStatefulWidget {
  const BrowseReadingListsScreen({super.key});

  @override
  ConsumerState<BrowseReadingListsScreen> createState() =>
      _BrowseReadingListsScreenState();
}

class _BrowseReadingListsScreenState
    extends ConsumerState<BrowseReadingListsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String? _selectedListType;
  String? _selectedAttribution;
  int _page = 1;

  static const _listTypes = [
    null,
    "EVENT",
    "STORY",
    "CHARACTERS",
    "CREATOR",
    "TEAMS",
    "MASTER",
  ];

  static const _attributionSources = [
    null,
    "CBRO",
    "CMRO",
    "CBH",
    "CBT",
    "MG",
    "HTLC",
    "LOCG",
    "OTHER",
  ];

  String _listTypeLabel(String? t) =>
      t == null ? "All types" : t[0] + t.substring(1).toLowerCase();

  String _attributionLabel(String? s) => s ?? "All sources";

  MetronReadingListFilter get _filter => MetronReadingListFilter(
    page: _page,
    name: _searchController.text.trim().isEmpty
        ? null
        : _searchController.text.trim(),
    listType: _selectedListType,
    attributionSource: _selectedAttribution,
  );

  void _choose({
    required String title,
    required List<String?> values,
    required String Function(String?) labelOf,
    required String? selected,
    required ValueChanged<String?> onSelected,
  }) {
    TakionBottomSheet.show<void>(
      context: context,
      title: title,
      child: SingleChildScrollView(
        child: ChoiceRows<String?>(
          choices: [
            for (final value in values)
              (value: value, label: labelOf(value), icon: null),
          ],
          selected: {selected},
          onSelected: (value) {
            Navigator.pop(context);
            setState(() {
              onSelected(value);
              _page = 1;
            });
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final async = ref.watch(metronReadingListBrowseProvider(_filter));
    final importedListsAsync = ref.watch(localReadingListsProvider);
    final importedLists =
        importedListsAsync.value ?? const <LocalReadingList>[];
    final previewItemsMap = ref.watch(metronListPreviewItemsProvider);

    return BrowsePagedListScreen<MetronReadingList>(
      title: "Browse reading lists",
      pageAsync: async,
      onRefresh: () async {
        ref.invalidate(metronReadingListBrowseProvider(_filter));
      },
      onPrevious: () => setState(() => _page--),
      onNext: () => setState(() => _page++),
      emptyMessage: "No reading lists found.",
      emptyIcon: Icons.list_alt_outlined,
      errorPrefix: "Failed to load",
      header: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Icon(Icons.search, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: "Search reading lists",
                        border: InputBorder.none,
                        isDense: true,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: theme.textTheme.bodyLarge,
                      onChanged: (value) {
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 400),
                          () {
                            if (mounted) {
                              setState(() => _page = 1);
                            }
                          },
                        );
                      },
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _page = 1);
                      },
                    ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              spacing: GroupedSurface.gap,
              children: [
                Expanded(
                  child: ConnectedToggle(
                    isFirst: true,
                    isLast: false,
                    isButton: true,
                    isOn: _selectedListType != null,
                    icon: Icons.expand_more,
                    label: _listTypeLabel(_selectedListType),
                    onTap: () => _choose(
                      title: "Type",
                      values: _listTypes,
                      labelOf: _listTypeLabel,
                      selected: _selectedListType,
                      onSelected: (value) => _selectedListType = value,
                    ),
                  ),
                ),
                Expanded(
                  child: ConnectedToggle(
                    isFirst: false,
                    isLast: true,
                    isButton: true,
                    isOn: _selectedAttribution != null,
                    icon: Icons.expand_more,
                    label: _attributionLabel(_selectedAttribution),
                    onTap: () => _choose(
                      title: "Source",
                      values: _attributionSources,
                      labelOf: _attributionLabel,
                      selected: _selectedAttribution,
                      onSelected: (value) => _selectedAttribution = value,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      itemBuilder: (context, list, index, total) {
        final localList = importedLists.cast<LocalReadingList?>().firstWhere(
          (l) => l?.metronSourceId == list.id,
          orElse: () => null,
        );

        final previewItems =
            previewItemsMap[list.id]
                ?.map(
                  (item) => LocalReadingListItem(
                    targetId: "issue-${item.issueId}",
                    isSeries: false,
                    role: ItemRole.standard,
                    isRead: false,
                    seriesName: item.seriesName,
                    seriesVolume: item.seriesVolume,
                    issueNumber: item.issueNumber,
                  ),
                )
                .toList() ??
            const [];

        final displayList =
            localList ??
            LocalReadingList(
              id: "metron-${list.id}",
              title: list.name,
              description: "",
              isOrdered: true,
              contentType: ListContentType.issue,
              createdAt: list.modified ?? DateTime.now(),
              updatedAt: list.modified ?? DateTime.now(),
              items: previewItems,
              metronSourceId: list.id,
              metronAttributionSource: list.attributionSource,
              metronListType: list.listType,
            );

        return ReadingListCard(
          list: displayList,
          alreadyExists: localList != null,
          isMetronBrowse: true,
          isFirst: index == 0,
          isLast: index == total - 1,
          averageRating: list.averageRating,
          ratingCount: list.ratingCount,
          onTap: () {
            context.pushRoute(ReadingListDetailsRoute(id: list.id));
          },
        );
      },
    );
  }
}
