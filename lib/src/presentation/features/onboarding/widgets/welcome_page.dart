import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OnboardingPageScaffold(
      icon: SvgPicture.asset(
        "assets/branding/takion_logo.svg",
        height: 48,
        colorFilter: ColorFilter.mode(
          theme.colorScheme.primary,
          BlendMode.srcIn,
        ),
      ),
      title: Text.rich(
        TextSpan(
          text: "Welcome to ",
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
          children: [
            TextSpan(
              text: "Takion",
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
      subtitle:
          "Track your pulls, manage your collection and never miss a release.",
      content: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _FeatureCard(
            icon: Icons.shopping_bag_outlined,
            title: "Track pulls",
            description:
                "Add comics to your pull list and never miss an issue.",
          ),
          VGap(12),
          _FeatureCard(
            icon: Icons.inventory_2_outlined,
            title: "Manage collection",
            description: "Keep track of every comic you own with ease.",
          ),
          VGap(12),
          _FeatureCard(
            icon: Icons.notifications_outlined,
            title: "Release alerts",
            description: "Get notified when new issues are released.",
          ),
          VGap(12),
          _FeatureCard(
            icon: Icons.explore_outlined,
            title: "Discover comics",
            description: "Browse new releases and explore the catalogue.",
          ),
        ],
      ),
      buttons: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton(
            onPressed: onNext,
            child: const Text("Get started"),
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: context.spaced(const EdgeInsets.all(16)),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.cover),
      ),
      child: Row(
        children: [
          Icon(icon, size: 28, color: theme.colorScheme.primary),
          const HGap(16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(description, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
