import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_card.dart";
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
  MetronListFilter _filter = (name: "", type: null, source: null, page: 1);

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
            onSelected(value);
          },
        ),
      ),
    );
  }

  void _show({
    String? name,
    String? Function()? type,
    String? Function()? source,
  }) {
    setState(() {
      _filter = (
        name: name ?? _filter.name,
        type: type == null ? _filter.type : type(),
        source: source == null ? _filter.source : source(),
        page: 1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = metronReadingListsProvider(_filter);
    final imported = {
      for (final list
          in ref.watch(localReadingListsProvider).value ??
              const <LocalReadingList>[])
        ?list.metronSourceId: list,
    };

    return BrowsePagedListScreen<MetronReadingList>(
      title: "Browse reading lists",
      pageAsync: ref.watch(provider),
      onRefresh: ref.read(provider.notifier).refresh,
      onPage: (page) => setState(
        () => _filter = (
          name: _filter.name,
          type: _filter.type,
          source: _filter.source,
          page: page,
        ),
      ),
      emptyMessage: "No reading lists found.",
      emptyIcon: Icons.list_alt_outlined,
      header: Column(
        children: [
          ListSearchField(
            hint: "Search reading lists",
            onChanged: (name) => _show(name: name),
          ),
          SpacedPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              spacing: GroupedSurface.gap,
              children: [
                Expanded(
                  child: ConnectedToggle(
                    isFirst: true,
                    isLast: false,
                    isButton: true,
                    isOn: _filter.type != null,
                    icon: Icons.expand_more,
                    label: _listTypeLabel(_filter.type),
                    onTap: () => _choose(
                      title: "Type",
                      values: _listTypes,
                      labelOf: _listTypeLabel,
                      selected: _filter.type,
                      onSelected: (value) => _show(type: () => value),
                    ),
                  ),
                ),
                Expanded(
                  child: ConnectedToggle(
                    isFirst: false,
                    isLast: true,
                    isButton: true,
                    isOn: _filter.source != null,
                    icon: Icons.expand_more,
                    label: _attributionLabel(_filter.source),
                    onTap: () => _choose(
                      title: "Source",
                      values: _attributionSources,
                      labelOf: _attributionLabel,
                      selected: _filter.source,
                      onSelected: (value) => _show(source: () => value),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      itemBuilder: (context, list, index, total) {
        final localList = imported[list.id];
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
              items: const [],
              metronSourceId: list.id,
              metronAttributionSource: list.attributionSource,
              metronListType: list.listType,
            );

        return ReadingListCard(
          key: ValueKey(list.id),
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
