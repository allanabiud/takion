import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/browse/providers/browse_providers.dart";
import "package:takion/src/presentation/shared/widgets/browse_paged_list_screen.dart";
import "package:takion/src/presentation/shared/widgets/list_search_field.dart";

/// Everything Metron has of one kind, with a field to find one by name.
class GenericBrowseScreen<T> extends ConsumerStatefulWidget {
  const GenericBrowseScreen({
    super.key,
    required this.title,
    required this.provider,
    required this.itemBuilder,
    required this.emptyMessage,
    required this.emptyIcon,
  });

  final String title;
  final AsyncNotifierProvider<CatalogBrowse<T>, CatalogPage<T>> Function(
    BrowseArgs args,
  )
  provider;
  final Widget Function(BuildContext context, T item, int index, int total)
  itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  ConsumerState<GenericBrowseScreen<T>> createState() =>
      _GenericBrowseScreenState<T>();
}

class _GenericBrowseScreenState<T>
    extends ConsumerState<GenericBrowseScreen<T>> {
  BrowseArgs _args = (name: "", page: 1);

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider(_args);
    return BrowsePagedListScreen<T>(
      title: widget.title,
      pageAsync: ref.watch(provider),
      onRefresh: ref.read(provider.notifier).refresh,
      onPage: (page) => setState(() => _args = (name: _args.name, page: page)),
      emptyMessage: widget.emptyMessage,
      emptyIcon: widget.emptyIcon,
      header: ListSearchField(
        hint: "Filter by name",
        onChanged: (name) => setState(() => _args = (name: name, page: 1)),
      ),
      itemBuilder: widget.itemBuilder,
    );
  }
}
