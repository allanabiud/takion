import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";

ButtonStyle detailHeaderIconButtonStyle(ThemeData theme) {
  return IconButton.styleFrom(
    backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(
      alpha: 0.85,
    ),
    foregroundColor: theme.colorScheme.onSurface,
    shape: const CircleBorder(),
    fixedSize: const Size(40, 40),
    padding: EdgeInsets.zero,
  );
}

class EntityDetailActions extends StatelessWidget {
  const EntityDetailActions({
    super.key,
    this.onRefresh,
    this.onShare,
    this.onOpenInBrowser,
    this.onAddToReadingList,
    this.onToggleSubscription,
    this.isSubscribed = false,
    this.style,
  });

  final VoidCallback? onRefresh;
  final VoidCallback? onShare;
  final VoidCallback? onOpenInBrowser;
  final VoidCallback? onAddToReadingList;
  final VoidCallback? onToggleSubscription;
  final bool isSubscribed;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_EntityMenuAction>(
      tooltip: "More options",
      style: style,
      onSelected: (action) {
        switch (action) {
          case _EntityMenuAction.refresh:
            onRefresh?.call();
          case _EntityMenuAction.share:
            onShare?.call();
          case _EntityMenuAction.openInBrowser:
            onOpenInBrowser?.call();
          case _EntityMenuAction.addToReadingList:
            onAddToReadingList?.call();
          case _EntityMenuAction.toggleSubscription:
            onToggleSubscription?.call();
        }
      },
      itemBuilder: (context) => [
        if (onToggleSubscription != null)
          PopupMenuItem(
            value: _EntityMenuAction.toggleSubscription,
            child: Text(
              isSubscribed ? "Unsubscribe from series" : "Subscribe to series",
            ),
          ),
        if (onAddToReadingList != null)
          const PopupMenuItem(
            value: _EntityMenuAction.addToReadingList,
            child: Text("Add to reading list"),
          ),
        if (onRefresh != null)
          const PopupMenuItem(
            value: _EntityMenuAction.refresh,
            child: Text("Refresh"),
          ),
        if (onShare != null)
          const PopupMenuItem(
            value: _EntityMenuAction.share,
            child: Text("Share"),
          ),
        if (onOpenInBrowser != null)
          const PopupMenuItem(
            value: _EntityMenuAction.openInBrowser,
            child: Text("Open in Metron"),
          ),
      ],
    );
  }
}

enum _EntityMenuAction {
  refresh,
  share,
  openInBrowser,
  addToReadingList,
  toggleSubscription,
}

/// The favorite button of a details page, beside its title.
class FavoriteToggleButton extends StatelessWidget {
  const FavoriteToggleButton({
    super.key,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  final bool isFavorite;

  /// Null while the page is loading.
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Tooltip(
      message: isFavorite ? "Remove from favorites" : "Add to favorites",
      child: SizedBox.square(
        dimension: 44,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: isFavorite
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHigh,
            foregroundColor: isFavorite
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant,
            padding: EdgeInsets.zero,
            iconSize: 22,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.cover),
            ),
          ),
          onPressed: onToggleFavorite == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onToggleFavorite!();
                },
          child: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
        ),
      ),
    );
  }
}
