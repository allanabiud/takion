import "dart:math" as math;

import "package:flash/flash.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";

class TakionFlash {
  /// Returns a function that closes the message early. Undo has to be offered
  /// for less time than `IssueUndoService.holdTime`.
  static VoidCallback show({
    required BuildContext context,
    required String message,
    required IconData icon,
    required Color color,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    FlashController<dynamic>? shown;
    var isClosed = false;
    // Clear of the floating navigation bar, where the page has one.
    final media = MediaQuery.of(context);
    final bar = math.max(0.0, media.padding.bottom - media.viewPadding.bottom);
    showFlash<dynamic>(
      context: context,
      duration: duration ?? Duration(seconds: onAction != null ? 5 : 2),
      builder: (context, controller) {
        shown = controller;
        final theme = Theme.of(context);
        return FlashBar(
          controller: controller,
          behavior: FlashBehavior.floating,
          position: FlashPosition.bottom,
          margin: EdgeInsets.fromLTRB(16, 0, 16, bar + (bar > 0 ? 4 : 16)),
          padding: context.spaced(
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.group),
          ),
          clipBehavior: Clip.antiAlias,
          icon: Icon(icon, color: color, size: 22),
          content: actionLabel != null && onAction != null
              ? Row(
                  children: [
                    Expanded(
                      child: Text(
                        message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: color,
                        padding: context.spaced(
                          const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        onAction();
                        controller.dismiss();
                      },
                      child: Text(
                        actionLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                )
              : Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          elevation: 4,
        );
      },
    ).whenComplete(() => isClosed = true);
    return () {
      if (!isClosed) shown?.dismiss();
    };
  }

  static void success(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      icon: Icons.check_circle,
      color: Theme.of(context).colorScheme.primary,
    );
  }

  static void error(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      icon: Icons.error_outline,
      color: Theme.of(context).colorScheme.error,
    );
  }

  static void info(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      icon: Icons.info_outline,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
