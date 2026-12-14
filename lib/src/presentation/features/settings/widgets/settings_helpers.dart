import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";

/// A titled group of `SettingsRow`s, each on its own surface.
Widget buildSettingsGroup(
  BuildContext context,
  String title,
  List<Widget> rows,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: _groupTitle(context, title),
      ),
      const VGap(8),
      for (final (i, row) in rows.indexed)
        GroupedSurface(
          horizontalMargin: 0,
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          isFirst: i == 0,
          isLast: i == rows.length - 1,
          child: row,
        ),
    ],
  );
}

/// A titled surface for lines of text and numbers.
Widget buildSettingsPanel(
  BuildContext context,
  String title,
  List<Widget> children,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: _groupTitle(context, title),
      ),
      const VGap(8),
      Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.group),
        child: SpacedPadding(
          padding: const EdgeInsets.all(16),
          child: Column(children: children),
        ),
      ),
    ],
  );
}

Widget buildSettingsRow(String label, String value, {Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14),
            maxLines: 2,
            softWrap: true,
            overflow: TextOverflow.clip,
          ),
        ),
        const HGap(12),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 60),
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _groupTitle(BuildContext context, String title) {
  final theme = Theme.of(context);
  return Text(
    title,
    style: theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.primary,
    ),
  );
}

Widget buildSettingsSectionHeader(BuildContext context, String title) {
  return SpacedPadding(
    padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
    child: _groupTitle(context, title),
  );
}
