import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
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

/// Moves between the pages of a long list. The star replaces the page number
/// while a page loads.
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
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 3,
            children: [
              _PageButton(
                tooltip: "Previous page",
                icon: Icons.chevron_left,
                isFirst: true,
                onTap: isLoading ? null : onPrevious,
              ),
              Expanded(
                child: Material(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.inner),
                  child: Center(
                    child: isLoading
                        ? const StarLoader.small()
                        : Text(
                            "Page $currentPage of $totalPages",
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),
              _PageButton(
                tooltip: "Next page",
                icon: Icons.chevron_right,
                isFirst: false,
                onTap: isLoading ? null : onNext,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.tooltip,
    required this.icon,
    required this.isFirst,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool isFirst;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    final isEnabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isEnabled ? colors.secondaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.horizontal(
          left: isFirst ? outer : inner,
          right: isFirst ? inner : outer,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
            child: Icon(
              icon,
              color: isEnabled
                  ? colors.onSecondaryContainer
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
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({super.key, this.count = 8, this.hasSquareImages = false});

  final int count;
  final bool hasSquareImages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: "Loading",
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4),
        itemCount: count,
        itemBuilder: (context, index) => GroupedSurface(
          isFirst: index == 0,
          isLast: index == count - 1,
          child: ShimmerWidget(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  SkeletonBox(
                    width: 60,
                    height: hasSquareImages ? 60 : 90,
                    borderRadius: AppRadius.smallCover,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 170, height: 15),
                        SizedBox(height: 10),
                        SkeletonBox(width: 100, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
