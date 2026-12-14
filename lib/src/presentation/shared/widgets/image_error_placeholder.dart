import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";

Widget imageErrorPlaceholder(
  BuildContext context,
  String url,
  Object error, {
  String? label,
  IconData? icon,
  double? iconSize,
}) {
  AppLogger.warning("Image load failed: $url", error: error);
  final theme = Theme.of(context);
  return Container(
    color: label != null && label.isNotEmpty
        ? theme.colorScheme.secondaryContainer
        : theme.colorScheme.surfaceContainerHighest,
    child: Center(
      child: label != null && label.isNotEmpty
          ? Padding(
              padding: const EdgeInsets.all(4.0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontSize: iconSize ?? 24,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Icon(icon ?? Icons.broken_image, size: iconSize ?? 24),
    ),
  );
}
