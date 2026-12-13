import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/sharing/reading_list_sharing_service.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:uuid/uuid.dart";

enum _CreateOrImportMode { create, import }

enum _ImportChoice { replace, keepBoth }

class CreateOrImportLocalReadingListSheet extends ConsumerStatefulWidget {
  final ListContentType? initialContentType;
  final bool showModeToggle;

  const CreateOrImportLocalReadingListSheet({
    super.key,
    this.initialContentType,
    this.showModeToggle = true,
  });

  /// Returns the new list, if there is one.
  static Future<LocalReadingList?> show(BuildContext context) {
    return TakionBottomSheet.show<LocalReadingList>(
      context: context,
      title: "New reading list",
      child: const CreateOrImportLocalReadingListSheet(showModeToggle: true),
    );
  }

  static Future<LocalReadingList?> showCreateOnly(
    BuildContext context, {
    ListContentType? initialContentType,
  }) {
    return TakionBottomSheet.show<LocalReadingList>(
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
  bool _isBusy = false;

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

  Future<void> _submitCreate() async {
    if (_isBusy || !_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    await _save(
      LocalReadingList(
        id: const Uuid().v4(),
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        isOrdered: _isOrdered,
        contentType: _contentType,
        createdAt: now,
        updatedAt: now,
        items: const [],
      ),
      message: "Reading list created",
    );
  }

  Future<void> _save(LocalReadingList list, {required String message}) async {
    setState(() => _isBusy = true);
    try {
      await ref.read(localReadingListsProvider.notifier).addList(list);
      if (!mounted) return;
      TakionAlerts.success(context, message);
      Navigator.pop(context, list);
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not save the reading list",
      );
      setState(() => _isBusy = false);
    }
  }

  Future<void> _importFile() async {
    if (_isBusy) return;
    final LocalReadingList? list;
    final List<LocalReadingList> stored;
    try {
      list = await ref
          .read(readingListSharingServiceProvider)
          .pickReadingList();
      stored = await ref.read(localReadingListsProvider.future);
    } catch (e) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        e,
        userMessage: "Could not open the file",
      );
      return;
    }
    if (list == null || !mounted) return;

    final imported = list;
    final existing = stored
        .where(
          (other) =>
              other.id == imported.id ||
              (other.metronSourceId != null &&
                  other.metronSourceId == imported.metronSourceId) ||
              (other.metronArcId != null &&
                  other.metronArcId == imported.metronArcId),
        )
        .firstOrNull;
    if (existing == null) {
      await _save(imported, message: "Reading list imported");
      return;
    }
    if (existing.isMetronImported) {
      TakionAlerts.info(context, "You already follow this list");
      Navigator.pop(context, existing);
      return;
    }
    final choice = await _askAboutExisting(existing);
    if (choice == null || !mounted) return;
    await _save(
      choice == _ImportChoice.replace
          ? imported.copyWith(id: existing.id, createdAt: existing.createdAt)
          : imported.copyWith(id: const Uuid().v4()),
      message: choice == _ImportChoice.replace
          ? "Reading list replaced"
          : "Reading list imported",
    );
  }

  Future<_ImportChoice?> _askAboutExisting(LocalReadingList existing) =>
      showDialog<_ImportChoice>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("You already have this list"),
          content: Text(
            "Replace \"${existing.title}\" with the one in the file, or keep "
            "both?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, _ImportChoice.replace),
              child: const Text("Replace"),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, _ImportChoice.keepBoth),
              child: const Text("Keep both"),
            ),
          ],
        ),
      );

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
            const VGap(24),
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
            textCapitalization: TextCapitalization.sentences,
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? "Give the list a title" : null,
          ),
          const VGap(16),
          TextFormField(
            controller: _descController,
            decoration: const InputDecoration(
              labelText: "Description",
              hintText: "Optional",
            ),
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
          ),
          const VGap(16),
          const Text(
            "Content type",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const VGap(8),
          ConnectedButtonGroup(
            buttons: const [
              ConnectedButton(value: ListContentType.issue, label: "Issues"),
              ConnectedButton(value: ListContentType.series, label: "Series"),
            ],
            selected: _contentType,
            onSelected: (v) => setState(() => _contentType = v),
          ),
          const VGap(16),
          SheetRows(
            children: [
              SettingsSwitchRow(
                icon: Icons.format_list_numbered,
                title: "Read in order",
                subtitle: "Numbers the comics and keeps your place",
                value: _isOrdered,
                onChanged: (v) => setState(() => _isOrdered = v),
              ),
            ],
          ),
          const VGap(24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isBusy ? null : _submitCreate,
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
            onPressed: _isBusy ? null : _importFile,
            icon: const Icon(Icons.file_open_outlined),
            label: const Text("Choose file"),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
        ),
        const VGap(12),
        Text(
          "Reading lists shared from Takion are .takion files",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
