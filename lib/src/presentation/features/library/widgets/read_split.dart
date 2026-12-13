import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The library in two halves: what has been read, and what is still to be
/// read, each with its number and the newest cover.
class ReadSplit extends StatelessWidget {
  const ReadSplit({
    super.key,
    required this.read,
    required this.unread,
    required this.readCover,
    required this.unreadCover,
    required this.corners,
    required this.onRead,
    required this.onUnread,
  });

  final int read;
  final int unread;
  final String? readCover;
  final String? unreadCover;
  final BorderRadius corners;
  final VoidCallback onRead;
  final VoidCallback onUnread;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const inner = Radius.circular(AppRadius.inner);
    return Row(
      spacing: GroupedSurface.gap,
      children: [
        Expanded(
          child: _Side(
            count: read,
            label: "Read",
            cover: readCover,
            mark: DecoratedBox(
              decoration: ShapeDecoration(
                color: colors.onPrimary,
                shape: StatusIndicatorIcons.seal,
              ),
              child: Icon(Icons.check_rounded, size: 14, color: colors.primary),
            ),
            color: colors.primary,
            ink: colors.onPrimary,
            corners: corners.copyWith(topRight: inner, bottomRight: inner),
            onTap: onRead,
          ),
        ),
        Expanded(
          child: _Side(
            count: unread,
            label: "To read",
            cover: unreadCover,
            mark: Icon(
              Icons.menu_book_outlined,
              size: 20,
              color: colors.onPrimaryContainer,
            ),
            color: colors.primaryContainer,
            ink: colors.onPrimaryContainer,
            corners: corners.copyWith(topLeft: inner, bottomLeft: inner),
            onTap: onUnread,
          ),
        ),
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({
    required this.count,
    required this.label,
    required this.cover,
    required this.mark,
    required this.color,
    required this.ink,
    required this.corners,
    required this.onTap,
  });

  final int count;
  final String label;
  final String? cover;
  final Widget mark;
  final Color color;
  final Color ink;
  final BorderRadius corners;
  final VoidCallback onTap;

  static const double _coverWidth = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cover = this.cover;
    return Semantics(
      button: true,
      label: "$label, $count",
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: color,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Stack(
            children: [
              SpacedPadding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  8,
                  cover == null ? 14 : _coverWidth + 12,
                  8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedCounterText(
                              value: count,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                          ),
                          Row(
                            spacing: 6,
                            children: [
                              SizedBox.square(dimension: 20, child: mark),
                              Expanded(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (cover != null)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: _coverWidth,
                  child: EntityCover(
                    key: ValueKey(cover),
                    imageUrl: cover,
                    corners: const BorderRadius.horizontal(
                      left: Radius.circular(AppRadius.inner),
                    ),
                    cacheWidth: 140,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
