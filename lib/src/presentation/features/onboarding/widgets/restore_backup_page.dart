import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_counts.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/features/reading_lists/providers/local_reading_lists_provider.dart";

enum RestoreStatus {
  waiting,
  fromDrive,
  fromFile,
  restored,

  /// Drive had no backup yet, but new ones are made from now on.
  nothingFound;

  bool get isRunning => this == fromDrive || this == fromFile;
}

class RestoreBackupPage extends StatelessWidget {
  const RestoreBackupPage({
    super.key,
    required this.status,
    required this.onLocalRestore,
    required this.onDriveRestore,
    required this.onContinue,
    required this.onBack,
  });

  final RestoreStatus status;
  final VoidCallback onLocalRestore;
  final VoidCallback onDriveRestore;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDone =
        status == RestoreStatus.restored ||
        status == RestoreStatus.nothingFound;

    return OnboardingPageScaffold(
      key: ValueKey(isDone),
      hero: isDone
          ? OnboardingBadge(
              color: colors.tertiaryContainer,
              child: Icon(
                Icons.check_rounded,
                size: 96,
                color: colors.onTertiaryContainer,
              ),
            )
          : OnboardingBadge(
              color: colors.primaryContainer,
              child: Icon(
                Icons.settings_backup_restore,
                size: 84,
                color: colors.onPrimaryContainer,
              ),
            ),
      title: TextSpan(
        text: switch (status) {
          RestoreStatus.restored => "Welcome back",
          RestoreStatus.nothingFound => "Backup is on",
          _ => "Used Takion before?",
        },
      ),
      subtitle: switch (status) {
        RestoreStatus.restored => "Everything from your backup is here again.",
        RestoreStatus.nothingFound =>
          "There was no backup on Google Drive yet. Your library is backed up "
              "there from now on.",
        _ => "Bring back your library and reading lists from a backup.",
      },
      content: switch (status) {
        RestoreStatus.restored => const _Restored(),
        RestoreStatus.nothingFound => null,
        _ => _Sources(
          status: status,
          onDrive: onDriveRestore,
          onFile: onLocalRestore,
        ),
      },
      actions: OnboardingActions(
        label: isDone ? "Continue" : "Start fresh",
        onPressed: onContinue,
        onBack: onBack,
        isLocked: status.isRunning,
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources({
    required this.status,
    required this.onDrive,
    required this.onFile,
  });

  final RestoreStatus status;
  final VoidCallback onDrive;
  final VoidCallback onFile;

  @override
  Widget build(BuildContext context) {
    final chevron = Icon(
      Icons.chevron_right,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final fromDrive = status == RestoreStatus.fromDrive;
    final fromFile = status == RestoreStatus.fromFile;
    return Column(
      children: [
        OnboardingRow(
          isFirst: true,
          isLast: false,
          leading: OnboardingIcon(Icons.cloud_outlined, isBusy: fromDrive),
          title: "From Google Drive",
          subtitle: fromDrive
              ? "Looking for your backup"
              : "Also keeps backing up there",
          trailing: status.isRunning ? null : chevron,
          onTap: status.isRunning ? null : onDrive,
        ),
        OnboardingRow(
          isFirst: false,
          isLast: true,
          leading: OnboardingIcon(Icons.folder_open, isBusy: fromFile),
          title: "From a file on this phone",
          subtitle: fromFile ? "Restoring your backup" : null,
          trailing: status.isRunning ? null : chevron,
          onTap: status.isRunning ? null : onFile,
        ),
      ],
    );
  }
}

class _Restored extends ConsumerWidget {
  const _Restored();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final comics = ref.watch(onboardingOwnedCountProvider).value ?? 0;
    final lists = ref.watch(localReadingListsProvider).value?.length ?? 0;
    return Column(
      children: [
        OnboardingRow(
          isFirst: true,
          isLast: false,
          leading: OnboardingIcon(
            Icons.inventory_2,
            color: colors.primaryContainer,
            foreground: colors.onPrimaryContainer,
          ),
          title: comics == 1 ? "1 comic" : "$comics comics",
        ),
        OnboardingRow(
          isFirst: false,
          isLast: true,
          leading: const OnboardingIcon(Icons.list_alt),
          title: lists == 1 ? "1 reading list" : "$lists reading lists",
        ),
      ],
    );
  }
}
