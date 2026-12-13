import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";

Widget buildSettingsGroup(
  BuildContext context,
  String title,
  List<Widget> children, {
  EdgeInsets? padding,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: _groupTitle(context, title),
      ),
      const SizedBox(height: 8),
      Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.group),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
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
        const SizedBox(width: 12),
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
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
    child: _groupTitle(context, title),
  );
}
