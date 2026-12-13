import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class ExpandableDescription extends StatefulWidget {
  const ExpandableDescription({super.key, required this.description});

  final String description;

  @override
  State<ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<ExpandableDescription> {
  static const _foldedLines = 4;
  static const double _padding = 16;
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = widget.description;
    final textStyle = theme.textTheme.bodyMedium?.copyWith(height: 1.45);

    return TitledSection(
      title: "Summary",
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.group),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - _padding * 2;
            double heightOf(int maxLines) => textBlockHeight(
              context,
              [description],
              style: textStyle,
              width: width,
              maxLines: maxLines,
            );
            final fullHeight = heightOf(1000);
            final foldedHeight = heightOf(_foldedLines);
            // Folding away a single line would save nothing.
            final canFold = fullHeight > heightOf(_foldedLines + 1);

            return InkWell(
              onTap: canFold
                  ? () => setState(() => _isExpanded = !_isExpanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(_padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRect(
                      child: AnimatedAlign(
                        duration: AppMotion.of(
                          context,
                          AppMotion.standardDuration,
                        ),
                        curve: AppMotion.standard,
                        alignment: AlignmentDirectional.topStart,
                        heightFactor: canFold && !_isExpanded
                            ? foldedHeight / fullHeight
                            : 1,
                        child: Text(description, style: textStyle),
                      ),
                    ),
                    if (canFold) ...[
                      const SizedBox(height: 10),
                      Row(
                        spacing: 4,
                        children: [
                          Text(
                            _isExpanded ? "Show less" : "Read more",
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          AnimatedRotation(
                            turns: _isExpanded ? 0.5 : 0,
                            duration: AppMotion.of(
                              context,
                              AppMotion.standardDuration,
                            ),
                            curve: AppMotion.standard,
                            child: Icon(
                              Icons.expand_more,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
