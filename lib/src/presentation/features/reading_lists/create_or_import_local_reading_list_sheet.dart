import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/sharing/reading_list_sharing_service.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:uuid/uuid.dart";

enum _CreateOrImportMode { create, import }

class CreateOrImportLocalReadingListSheet extends ConsumerStatefulWidget {
  final ListContentType? initialContentType;
  final bool showModeToggle;

  const CreateOrImportLocalReadingListSheet({
    super.key,
    this.initialContentType,
    this.showModeToggle = true,
  });

  static Future<void> show(BuildContext context) {
    return TakionBottomSheet.show<void>(
      context: context,
      title: "New reading list",
      child: const CreateOrImportLocalReadingListSheet(showModeToggle: true),
    );
  }

  static Future<void> showCreateOnly(
    BuildContext context, {
    ListContentType? initialContentType,
  }) {
    return TakionBottomSheet.show<void>(
      context: context,
      title: "Create reading list",
      child: CreateOrImportLocalReadingListSheet(
        showModeToggle: false,
        initialContentType: initialContentType,
      ),
    );
  }

  @override
  ConsumerState<CreateOrImportLocalReadingListSheet> createState() =>
      _CreateOrImportLocalReadingListSheetState();
}

class _CreateOrImportLocalReadingListSheetState
    extends ConsumerState<CreateOrImportLocalReadingListSheet> {
  _CreateOrImportMode _mode = _CreateOrImportMode.create;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  bool _isOrdered = true;
  late ListContentType _contentType;

  @override
  void initState() {
    super.initState();
    _contentType = widget.initialContentType ?? ListContentType.issue;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submitCreate() {
    if (!_formKey.currentState!.validate()) return;

    final newList = LocalReadingList(
      id: const Uuid().v4(),
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      isOrdered: _isOrdered,
      contentType: _contentType,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      items: [],
    );

    ref.read(localReadingListsProvider.notifier).addList(newList);
    TakionAlerts.success(context, "Reading list created");
    Navigator.pop(context);
  }

  Future<void> _importFile() async {
    final list = await ref
        .read(readingListSharingServiceProvider)
        .importReadingList();
    if (list != null) {
      final existingLists = ref.read(localReadingListsProvider).value ?? [];
      if (existingLists.any((l) => l.id == list.id)) {
        if (mounted) {
          TakionAlerts.error(context, "Reading list already exists");
        }
        return;
      }
      await ref.read(localReadingListsProvider.notifier).addList(list);
      if (mounted) {
        TakionAlerts.success(context, "Reading list imported");
        Navigator.pop(context);
      }
    } else {
      if (mounted) {
        TakionAlerts.error(context, "Failed to import reading list");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showToggle = widget.showModeToggle;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showToggle) ...[
            ConnectedButtonGroup(
              buttons: const [
                ConnectedButton(
                  value: _CreateOrImportMode.create,
                  label: "Create",
                ),
                ConnectedButton(
                  value: _CreateOrImportMode.import,
                  label: "Import",
                ),
              ],
              selected: _mode,
              onSelected: (v) => setState(() => _mode = v),
            ),
            const SizedBox(height: 24),
          ],
          if (_mode == _CreateOrImportMode.create) _buildCreateForm(),
          if (_mode == _CreateOrImportMode.import) _buildImportSection(),
        ],
      ),
    );
  }

  Widget _buildCreateForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: "Title",
              hintText: "e.g. Batman: Knightfall",
            ),
            validator: (v) => v?.isEmpty == true ? "Required" : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descController,
            decoration: const InputDecoration(
              labelText: "Description",
              hintText: "Optional summary...",
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          const Text(
            "Content type",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ConnectedButtonGroup(
            buttons: const [
              ConnectedButton(value: ListContentType.issue, label: "Issues"),
              ConnectedButton(value: ListContentType.series, label: "Series"),
            ],
            selected: _contentType,
            onSelected: (v) => setState(() => _contentType = v),
          ),
          const SizedBox(height: 16),
          SheetRows(
            children: [
              SettingsSwitchRow(
                icon: Icons.format_list_numbered,
                title: "Ordered list",
                value: _isOrdered,
                onChanged: (v) => setState(() => _isOrdered = v),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitCreate,
              child: const Text("Create list"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportSection() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _importFile,
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text("Select file"),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "Import a .takion reading list file",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
