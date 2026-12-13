import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";

/// Finds entries of the list below it by name, once typing has stopped.
class ListSearchField extends StatefulWidget {
  const ListSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
  });

  final String hint;

  /// Called with the text without spaces around it.
  final ValueChanged<String> onChanged;

  @override
  State<ListSearchField> createState() => _ListSearchFieldState();
}

class _ListSearchFieldState extends State<ListSearchField> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      AppDurations.searchDebounce,
      () => widget.onChanged(text.trim()),
    );
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    widget.onChanged("");
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SpacedPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Material(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              const HGap(16),
              Icon(Icons.search, color: colors.onSurfaceVariant),
              const HGap(12),
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    border: InputBorder.none,
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: theme.textTheme.bodyLarge,
                  onChanged: _onChanged,
                ),
              ),
              ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const HGap(16)
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        tooltip: "Clear",
                        onPressed: _clear,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
