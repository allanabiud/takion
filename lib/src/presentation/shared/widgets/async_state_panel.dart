import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/errors/app_failure.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";
import "package:takion/src/presentation/shared/widgets/status_indicator_icons.dart";

class AsyncStatePanel extends StatelessWidget {
  final bool _isLoading;
  final bool _isError;
  final bool _isEmpty;
  final String? message;
  final String? title;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final String retryLabel;
  final IconData? icon;
  final EdgeInsetsGeometry padding;

  const AsyncStatePanel.loading({
    super.key,
    this.message,
    this.padding = const EdgeInsets.all(24),
  }) : title = null,
       errorMessage = null,
       onRetry = null,
       retryLabel = "Retry",
       icon = null,
       _isLoading = true,
       _isError = false,
       _isEmpty = false;

  const AsyncStatePanel.error({
    super.key,
    required this.errorMessage,
    this.title,
    this.onRetry,
    this.retryLabel = "Retry",
    this.icon = Icons.error_outline,
    this.padding = const EdgeInsets.all(24),
  }) : message = null,
       _isLoading = false,
       _isError = true,
       _isEmpty = false;

  const AsyncStatePanel.empty({
    super.key,
    required String message,
    this.title,
    this.icon = Icons.inbox_outlined,
    VoidCallback? onAction,
    String actionLabel = "Explore",
    this.padding = const EdgeInsets.all(24),
  }) : message = null,
       errorMessage = message,
       onRetry = onAction,
       retryLabel = actionLabel,
       _isLoading = false,
       _isError = false,
       _isEmpty = true;

  factory AsyncStatePanel.fromFailure({
    Key? key,
    required AppFailure failure,
    VoidCallback? onRetry,
    EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  }) => AsyncStatePanel.error(
    key: key,
    title: failure.title,
    errorMessage: failure.userMessage,
    icon: switch (failure) {
      NetworkFailure() => Icons.wifi_off_outlined,
      AuthFailure() => Icons.lock_outline,
      RateLimitFailure() => Icons.speed_outlined,
      ServerFailure() => Icons.cloud_off_outlined,
      NotFoundFailure() => Icons.search_off_outlined,
      UnknownFailure() => Icons.error_outline,
    },
    onRetry: onRetry,
    padding: padding,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final Color effectiveIconColor;
    final Color effectiveIconBg;
    if (_isError) {
      effectiveIconColor = theme.colorScheme.error;
      effectiveIconBg = theme.colorScheme.errorContainer.withValues(alpha: 0.4);
    } else if (_isEmpty) {
      effectiveIconColor = theme.colorScheme.primary;
      effectiveIconBg = theme.colorScheme.primaryContainer.withValues(
        alpha: 0.4,
      );
    } else {
      effectiveIconColor = theme.colorScheme.tertiary;
      effectiveIconBg = theme.colorScheme.tertiaryContainer.withValues(
        alpha: 0.4,
      );
    }

    return Center(
      child: Padding(
        padding: padding,
        child: _isLoading
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const StarLoader(),
                  if (message != null) ...[
                    const VGap(12),
                    Text(
                      message!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Container(
                      padding: context.spaced(const EdgeInsets.all(24)),
                      decoration: ShapeDecoration(
                        color: effectiveIconBg,
                        shape: StatusIndicatorIcons.seal,
                      ),
                      child: Icon(icon, size: 36, color: effectiveIconColor),
                    ),
                    const VGap(16),
                  ],
                  if (title != null) ...[
                    Text(
                      title!,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const VGap(8),
                  ],
                  Text(
                    errorMessage ?? "Something went wrong.",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (onRetry != null) ...[
                    const VGap(16),
                    FilledButton.tonal(
                      onPressed: onRetry,
                      child: Text(retryLabel),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
