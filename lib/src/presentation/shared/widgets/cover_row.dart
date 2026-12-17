import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";

/// The layout of every list row with a picture: the picture, the name with the
/// full width, and the lines that belong to it.
class CoverRow extends StatelessWidget {
  const CoverRow({
    super.key,
    required this.isFirst,
    required this.isLast,
    required this.cover,
    required this.title,
    this.titleMaxLines = 3,
    this.subtitle,
    this.children = const [],
    this.footer,
    this.trailing,
    this.selected = false,
    this.horizontalMargin = 16,
    this.onTap,
    this.onLongPress,
    this.coverWidth,
  });

  final bool isFirst;
  final bool isLast;
  final Widget cover;
  final String title;
  final int titleMaxLines;
  final String? subtitle;

  /// Lines below the subtitle.
  final List<Widget> children;

  /// The last line, which stays at the bottom of a comic's cover.
  final Widget? footer;
  final Widget? trailing;
  final bool selected;
  final double horizontalMargin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Set for the cover of a comic. It then fills that side of the row, from
  /// top to bottom.
  final double? coverWidth;

  /// The width and corners of a comic's cover in a row.
  static double comicWidthOf(BuildContext context) =>
      AppSpacing.of(context).cover(76);
  static const BorderRadius comicCorners = BorderRadius.horizontal(
    right: Radius.circular(AppRadius.inner),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = this.subtitle?.trim();
    final coverWidth = this.coverWidth;
    final spacing = AppSpacing.of(context);
    final inset = spacing.size(10);
    final side = spacing.size(14);

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: footer == null
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty)
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: selected ? colors.onPrimaryContainer : null,
                ),
                maxLines: titleMaxLines,
                overflow: TextOverflow.ellipsis,
              ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected
                      ? colors.onPrimaryContainer
                      : colors.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            ...children,
          ],
        ),
        if (footer case final footer?)
          SpacedPadding(padding: const EdgeInsets.only(top: 6), child: footer),
      ],
    );

    final Widget content;
    if (coverWidth == null) {
      content = SpacedPadding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            cover,
            const HGap(14),
            Expanded(child: text),
            if (trailing != null) ...[const HGap(8), trailing!],
          ],
        ),
      );
    } else {
      content = Stack(
        children: [
          // The text decides the height, and the cover fills it.
          Padding(
            padding: EdgeInsets.fromLTRB(coverWidth + side, inset, side, inset),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: coverWidth * 1.5 - 2 * inset,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: coverWidth * 1.5 - 2 * inset,
                      ),
                      child: text,
                    ),
                  ),
                  if (trailing != null) ...[const HGap(8), trailing!],
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: coverWidth,
            child: cover,
          ),
        ],
      );
    }

    return SpacedPadding(
      padding: EdgeInsets.only(top: isFirst ? 4 : 0, bottom: isLast ? 12 : 0),
      child: GroupedSurface(
        isFirst: isFirst,
        isLast: isLast,
        selected: selected,
        horizontalMargin: horizontalMargin,
        onTap: onTap,
        onLongPress: onLongPress,
        child: content,
      ),
    );
  }
}

/// A comic's row while it loads: a [CoverRow] with gaps where its cover, name,
/// number and last line will be, so the row keeps its size when they arrive.
class CoverRowSkeleton extends StatelessWidget {
  const CoverRowSkeleton({
    super.key,
    required this.isFirst,
    required this.isLast,
    this.titleWidth = 150,
    this.horizontalMargin = 16,
  });

  final bool isFirst;
  final bool isLast;

  /// Vary it from row to row, as names differ.
  final double titleWidth;
  final double horizontalMargin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CoverRow(
      isFirst: isFirst,
      isLast: isLast,
      horizontalMargin: horizontalMargin,
      coverWidth: CoverRow.comicWidthOf(context),
      cover: const SkeletonBox(corners: CoverRow.comicCorners),
      title: "",
      footer: SkeletonLine(width: 90, style: theme.textTheme.bodyMedium),
      children: [
        SkeletonLine(
          width: titleWidth,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: SkeletonLine(
            width: 40,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
