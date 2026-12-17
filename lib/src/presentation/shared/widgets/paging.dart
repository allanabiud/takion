import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/widgets/cover_row.dart";
import "package:takion/src/presentation/shared/widgets/floating_dock.dart";
import "package:takion/src/presentation/shared/widgets/shimmer_widget.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// A thin loading line along the bottom edge of an [AppBar]. It takes up no
/// height, so the page stays where it is when loading starts and ends.
class AppBarLoadingLine extends StatelessWidget implements PreferredSizeWidget {
  const AppBarLoadingLine({super.key, required this.isLoading});

  final bool isLoading;

  @override
  Size get preferredSize => Size.zero;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 0,
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        minHeight: 3,
        maxHeight: 3,
        child: AnimatedOpacity(
          opacity: isLoading ? 1 : 0,
          duration: AppMotion.of(context, AppMotion.fadeDuration),
          child: isLoading
              ? const LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Moves between the pages of a long list, from a pill that floats above it.
/// The star replaces the page number while a page loads.
class PageBar extends StatelessWidget {
  const PageBar({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.isLoading,
    required this.onPrevious,
    required this.onNext,
  });

  final int currentPage;
  final int totalPages;
  final bool isLoading;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FloatingDock(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PageButton(
              tooltip: "Previous page",
              icon: Icons.chevron_left,
              onTap: isLoading ? null : onPrevious,
            ),
            Semantics(
              label: "Page $currentPage of $totalPages",
              liveRegion: true,
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 96),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: isLoading
                      ? const StarLoader.small(size: 24)
                      : Text.rich(
                          TextSpan(
                            text: "$currentPage",
                            children: [
                              TextSpan(
                                text: " / $totalPages",
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
            _PageButton(
              tooltip: "Next page",
              icon: Icons.chevron_right,
              onTap: isLoading ? null : onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isEnabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isEnabled
            ? colors.primary
            : colors.onSurface.withValues(alpha: 0.08),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        animationDuration: AppMotion.of(context, AppMotion.fadeDuration),
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: SizedBox(
            width: 64,
            height: 48,
            child: Icon(
              icon,
              color: isEnabled
                  ? colors.onPrimary
                  : colors.onSurface.withValues(alpha: 0.38),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades a list that is being replaced, and ignores taps on it.
class SliverStale extends StatelessWidget {
  const SliverStale({super.key, required this.isStale, required this.sliver});

  final bool isStale;
  final Widget sliver;

  @override
  Widget build(BuildContext context) => SliverIgnorePointer(
    ignoring: isStale,
    sliver: SliverAnimatedOpacity(
      opacity: isStale ? 0.5 : 1,
      duration: AppMotion.of(context, AppMotion.fadeDuration),
      sliver: sliver,
    ),
  );
}

/// Stands in for a list of rows the first time it loads.
/// The picture at the side of the rows a [RowsSkeleton] stands in for.
enum RowSkeletonImage {
  /// A comic's cover, filling the side of the row (`IssueListTile`,
  /// `SeriesListTile`).
  comic,

  /// A person's round picture (`PersonListTile`).
  circle,

  /// A logo or picture in a tile of its own (`EntityListTile`).
  square,
}

/// Rows while a list loads for the first time, each at the size and with the
/// layout of the rows that will take their place.
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({
    super.key,
    this.count = 8,
    this.image = RowSkeletonImage.comic,
    this.imageSize = 64,
  });

  final int count;
  final RowSkeletonImage image;

  /// The side of a [RowSkeletonImage.square].
  final double imageSize;

  // Names differ in length, so the gaps for them do too.
  static const _widths = <double>[170, 130, 190, 110, 150, 175, 120, 160];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: "Loading",
      child: ShimmerWidget.gaps(
        child: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: count,
          itemBuilder: (context, index) {
            final isFirst = index == 0, isLast = index == count - 1;
            final width = _widths[index % _widths.length];
            if (image == RowSkeletonImage.comic) {
              return CoverRowSkeleton(
                isFirst: isFirst,
                isLast: isLast,
                titleWidth: width,
              );
            }
            final isCircle = image == RowSkeletonImage.circle;
            final side = isCircle ? 60.0 : imageSize;
            return CoverRow(
              isFirst: isFirst,
              isLast: isLast,
              title: "",
              cover: SkeletonBox(
                width: side,
                height: side,
                borderRadius: isCircle ? side / 2 : 12,
              ),
              children: [
                SkeletonLine(
                  width: width,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                SkeletonLine(width: 90, style: theme.textTheme.bodyMedium),
              ],
            );
          },
        ),
      ),
    );
  }
}
