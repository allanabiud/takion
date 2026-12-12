import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/shared/widgets/appearance_options.dart";

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return OnboardingPageScaffold(
      icon: Icon(
        Icons.palette_outlined,
        size: 48,
        color: theme.colorScheme.primary,
      ),
      title: Text(
        "Appearance",
        style: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: "Customize your theme and color.",
      content: const SingleChildScrollView(child: AppearanceOptions()),
      buttons: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton(
            onPressed: onContinue,
            child: const Text("Continue"),
          ),
        ),
      ],
    );
  }
}
