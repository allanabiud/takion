import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The library in two halves: what has been read, and what is still to be
/// read, each with its number and the newest covers.
class ReadSplit extends StatelessWidget {
  const ReadSplit({
    super.key,
    required this.read,
    required this.unread,
    required this.readCovers,
    required this.unreadCovers,
    required this.corners,
    required this.onRead,
    required this.onUnread,
  });

  final int read;
  final int unread;
  final List<String> readCovers;
  final List<String> unreadCovers;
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
            covers: readCovers,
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
            covers: unreadCovers,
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
    required this.covers,
    required this.mark,
    required this.color,
    required this.ink,
    required this.corners,
    required this.onTap,
  });

  final int count;
  final String label;
  final List<String> covers;
  final Widget mark;
  final Color color;
  final Color ink;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          child: SpacedPadding(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Row(
              spacing: 4,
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
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CoverFan.urls(
                  key: ValueKey(covers.isEmpty),
                  urls: covers.take(3).toList(),
                  cardWidth: AppSpacing.of(context).cover(34),
                  edgeColor: color,
                  opens: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
