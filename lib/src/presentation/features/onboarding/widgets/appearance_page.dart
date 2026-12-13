import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/features/onboarding/widgets/cover_wall.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/shared/widgets/appearance_options.dart";
import "package:takion/src/presentation/shared/widgets/comic_spines.dart";
import "package:takion/src/presentation/shared/widgets/cover_fan.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/status_indicator_icons.dart";

class AppearancePage extends StatelessWidget {
  const AppearancePage({
    super.key,
    required this.onContinue,
    required this.onBack,
  });

  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => OnboardingPageScaffold(
    title: const TextSpan(text: "Make it yours"),
    content: const SpacedPadding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_Preview(), VGap(20), AppearanceOptions(isShort: true)],
      ),
    ),
    actions: OnboardingActions(
      label: "Continue",
      onPressed: onContinue,
      onBack: onBack,
    ),
  );
}

/// What a series looks like with the chosen colors and spacing.
class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CoverFan(
                cardWidth: AppSpacing.of(context).cover(68),
                radius: AppRadius.smallCover,
                edgeColor: theme.colorScheme.surfaceContainer,
                cards: const [
                  BundledCover(
                    BundledCover.absoluteFlash,
                    radius: AppRadius.smallCover,
                  ),
                  BundledCover(
                    BundledCover.ghostSpider,
                    radius: AppRadius.smallCover,
                  ),
                  BundledCover(
                    BundledCover.descender,
                    radius: AppRadius.smallCover,
                  ),
                ],
              ),
              const HGap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Absolute Flash",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const VGap(8),
                    const StatusIndicatorIcons(
                      isPulled: true,
                      isCollected: true,
                      isRead: true,
                      isWishlisted: false,
                    ),
                    const VGap(10),
                    const ComicSpines(total: 12, read: 7),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
