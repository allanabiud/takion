import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/onboarding/widgets/cover_wall.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OnboardingPageScaffold(
      wall: const CoverWall(),
      hasProgress: false,
      logo: const OnboardingAppIcon(),
      title: TextSpan(
        text: "Welcome to ",
        children: [
          TextSpan(
            text: "Takion",
            style: TextStyle(color: colors.primary),
          ),
        ],
      ),
      subtitle: "Track the comics you pull, own and want.",
      content: SpacedPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: GroupedSurface.gap,
            children: [
              const _Feature(
                label: "Pulls",
                icon: OnboardingIcon(Icons.shopping_bag),
                isFirst: true,
              ),
              _Feature(
                label: "Collection",
                icon: OnboardingIcon(
                  Icons.inventory_2,
                  color: colors.primaryContainer,
                  foreground: colors.onPrimaryContainer,
                ),
              ),
              _Feature(
                label: "Wishlist",
                icon: OnboardingIcon(
                  Icons.bookmark,
                  color: colors.tertiaryContainer,
                  foreground: colors.onTertiaryContainer,
                ),
                isLast: true,
              ),
            ],
          ),
        ),
      ),
      actions: OnboardingActions(label: "Get started", onPressed: onNext),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.label,
    required this.icon,
    this.isFirst = false,
    this.isLast = false,
  });

  final String label;
  final Widget icon;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.horizontal(
            left: isFirst ? outer : inner,
            right: isLast ? outer : inner,
          ),
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          child: Column(
            children: [
              icon,
              const VGap(8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: theme.textTheme.labelLarge),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
