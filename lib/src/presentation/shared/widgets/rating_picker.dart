import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:flutter/services.dart";

class RatingPicker extends StatelessWidget {
  const RatingPicker({
    super.key,
    required this.selectedRating,
    required this.enabled,
    required this.onChanged,
    required this.onReset,
    this.iconSize = 44,
    this.inline = false,
    this.starGap = 0,
  });

  final int selectedRating;
  final bool enabled;
  final ValueChanged<int> onChanged;
  final VoidCallback onReset;
  final double iconSize;

  /// Puts the stars at the start and the clear button at the end.
  final bool inline;

  /// Room between the stars.
  final double starGap;

  void _updateRatingFromOffset(double localX, double totalWidth) {
    if (!enabled || totalWidth <= 0) return;
    final star = ((localX / totalWidth) * 5).floor() + 1;
    final clamped = star.clamp(1, 5);
    if (clamped != selectedRating) {
      if ((clamped - selectedRating).abs() >= 1) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
      onChanged(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showReset = selectedRating > 0;
    final totalWidth = iconSize * 5 + starGap * 4;

    Widget resetButton() {
      return SizedBox(
        width: iconSize,
        height: iconSize,
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: "Clear rating",
          visualDensity: VisualDensity.compact,
          constraints: BoxConstraints.tightFor(
            width: iconSize,
            height: iconSize,
          ),
          iconSize: iconSize * 0.8,
          onPressed: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  onReset();
                }
              : null,
          icon: Icon(
            Icons.do_not_disturb_on_outlined,
            color: theme.colorScheme.outline,
          ),
        ),
      );
    }

    Widget stars() {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) {
          _updateRatingFromOffset(details.localPosition.dx, totalWidth);
        },
        onHorizontalDragStart: (details) {
          _updateRatingFromOffset(details.localPosition.dx, totalWidth);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: starGap,
          children: [
            for (var starValue = 1; starValue <= 5; starValue++)
              IconButton(
                padding: EdgeInsets.zero,
                tooltip: "$starValue ${starValue == 1 ? 'star' : 'stars'}",
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: BoxConstraints.tightFor(
                  width: iconSize,
                  height: iconSize,
                ),
                iconSize: iconSize,
                onPressed: enabled
                    ? () {
                        HapticFeedback.lightImpact();
                        onChanged(starValue);
                      }
                    : null,
                icon: AnimatedScale(
                  scale: starValue <= selectedRating ? 1.15 : 1.0,
                  duration: AppMotion.of(
                    context,
                    const Duration(milliseconds: 150),
                  ),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    starValue <= selectedRating
                        ? Icons.star
                        : Icons.star_border,
                    color: starValue <= selectedRating
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    if (inline) {
      return Row(
        children: [stars(), const Spacer(), if (showReset) resetButton()],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite) {
          // A slot on each side keeps the stars centred and clear of the
          // button, which stays out of reach of a drag along them.
          return SizedBox(
            width: double.infinity,
            height: iconSize,
            child: Row(
              spacing: 8,
              children: [
                SizedBox(
                  width: iconSize,
                  child: showReset ? resetButton() : null,
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: stars()),
                  ),
                ),
                SizedBox(width: iconSize),
              ],
            ),
          );
        }

        return SizedBox(
          height: iconSize,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              stars(),
              if (showReset)
                Positioned(left: -(iconSize + 12), child: resetButton()),
            ],
          ),
        );
      },
    );
  }
}
