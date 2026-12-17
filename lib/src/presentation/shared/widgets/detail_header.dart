import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";

/// Measurements every details screen shares.
abstract final class DetailLayout {
  static const double sheetSize = 0.60;
  static const double sheetMaxSize = 0.9;
  static const BorderRadius sheetRadius = BorderRadius.vertical(
    top: Radius.circular(AppRadius.card),
  );
  static const double margin = 16;

  /// The space above each section of the sheet. Section titles add a little.
  static const double sectionGap = 14;
}

/// The bar at the top of a details sheet.
class DetailDragHandle extends StatelessWidget {
  const DetailDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 32,
        height: 4,
        margin: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// The top of a details sheet: the title, the lines that place it, the
/// favorite button, and then the page's main actions.
///
/// Every details screen uses this, so each part is always in the same place.
class DetailSheetHeader extends StatelessWidget {
  const DetailSheetHeader({
    super.key,
    required this.title,
    this.meta = const [],
    this.footer,
    this.favorite,
    this.actions,
  }) : _metaLines = 0;

  /// The same header while its page loads, with gaps for the title, its
  /// [metaLines] and the favorite button. [actions] may stand in for the
  /// page's buttons.
  const DetailSheetHeader.loading({
    super.key,
    int metaLines = 1,
    bool hasFavorite = true,
    this.actions,
  }) : title = null,
       meta = const [],
       footer = null,
       favorite = hasFavorite ? const _FavoriteGap() : null,
       _metaLines = metaLines;

  /// Null while it loads.
  final String? title;
  final int _metaLines;

  /// Lines under the title, from the most to the least specific.
  final List<Widget> meta;

  /// A last line that uses the full width, below the favorite button.
  final Widget? footer;

  /// A compact [FavoriteToggleButton].
  final Widget? favorite;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(
      context,
    ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold);
    return SpacedPadding(
      padding: const EdgeInsets.symmetric(horizontal: DetailLayout.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DetailDragHandle(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ConstrainedBox(
                  // As tall as the button, so a lone title lines up with it.
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title case final title?)
                        Text(title, style: titleStyle)
                      else
                        SkeletonLine(width: 200, style: titleStyle),
                      ...meta,
                      for (var i = 0; i < _metaLines; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: SkeletonLine(
                            width: i.isEven ? 160 : 120,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (favorite case final favorite?) ...[const HGap(12), favorite],
            ],
          ),
          ?footer,
          if (actions case final actions?) ...[const VGap(12), actions],
        ],
      ),
    );
  }
}

/// Where the favorite button will be.
class _FavoriteGap extends StatelessWidget {
  const _FavoriteGap();

  @override
  Widget build(BuildContext context) =>
      const SkeletonBox(width: 44, height: 44, borderRadius: 22);
}

/// A plain line under a details title.
class DetailMetaText extends StatelessWidget {
  const DetailMetaText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A line under a details title that opens another page.
class DetailLink extends StatelessWidget {
  const DetailLink({
    super.key,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  final String label;
  final VoidCallback? onTap;

  /// Shown right after the name.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.smallCover),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: Text.rich(
            TextSpan(
              text: "$label ",
              children: [
                // Inline, so they follow the last word of a wrapped name.
                if (trailing case final trailing?)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2, right: 2),
                      child: trailing,
                    ),
                  ),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(Icons.chevron_right, size: 18, color: color),
                ),
              ],
            ),
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ),
    );
  }
}

/// The shape and size of the buttons under a details title.
ButtonStyle detailActionButtonStyle(ThemeData theme) {
  return FilledButton.styleFrom(
    minimumSize: const Size(0, 52),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    textStyle: theme.textTheme.titleMedium,
    iconSize: 22,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.cover),
    ),
  );
}

/// A main action with smaller icon actions after it.
class DetailActionRow extends StatelessWidget {
  const DetailActionRow({
    super.key,
    required this.primary,
    this.secondary = const [],
  });

  final Widget primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(child: primary),
          ...secondary,
        ],
      ),
    );
  }
}

/// A square icon action for [DetailActionRow.secondary].
class DetailIconAction extends StatelessWidget {
  const DetailIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: FilledButton.tonal(
        style: detailActionButtonStyle(theme).copyWith(
          backgroundColor: WidgetStatePropertyAll(
            theme.colorScheme.surfaceContainerHigh,
          ),
          foregroundColor: WidgetStatePropertyAll(
            theme.colorScheme.onSurfaceVariant,
          ),
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
        ),
        onPressed: onPressed,
        child: Icon(icon),
      ),
    );
  }
}
