import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/issue_details/issue_my_details_sheets.dart";
import "package:takion/src/presentation/features/issues/issue_status_editor.dart";
import "package:takion/src/presentation/features/issues/providers/issue_my_details_provider.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_flash.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Collected, Read and Wishlist switches for one issue, with the rating and
/// the user's copy shown once they apply.
///
/// Key this by issue ID. It keeps unsaved edits for the issue it started with.
class IssueActionPanel extends ConsumerStatefulWidget {
  const IssueActionPanel({
    super.key,
    required this.issueId,
    required this.issueContext,
    required this.enabled,
  });

  final int issueId;
  final ScrobbleIssueContext issueContext;

  /// False while the issue is loading.
  final bool enabled;

  @override
  ConsumerState<IssueActionPanel> createState() => _IssueActionPanelState();
}

class _IssueActionPanelState extends ConsumerState<IssueActionPanel>
    with IssueStatusEditor {
  static const _undoTime = Duration(seconds: 5);

  late final BuildContext _screenContext;
  VoidCallback? _closeUndo;

  @override
  int get issueId => widget.issueId;

  @override
  ScrobbleIssueContext get issueContext => widget.issueContext;

  @override
  BuildContext get alertContext => _screenContext;

  @override
  void initState() {
    super.initState();
    // Undo stays available after swiping to another issue.
    _screenContext = Navigator.of(context).context;
  }

  @override
  void didUpdateWidget(IssueActionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateIssueContext();
  }

  @override
  void onEdited(IssueStatusValues before) => _closeUndo?.call();

  @override
  void onSaved(
    IssueStatusValues before,
    IssueStatusValues after,
    IssueSnapshot snapshot,
  ) {
    final message = _undoMessage(before, after, snapshot);
    if (message == null || !_screenContext.mounted) return;

    _closeUndo = TakionFlash.show(
      context: _screenContext,
      message: message,
      icon: Icons.check_circle,
      color: Theme.of(_screenContext).colorScheme.primary,
      actionLabel: "Undo",
      onAction: () => _undo(before, snapshot),
      duration: _undoTime,
    );
  }

  /// Only changes that are hard to take back get a message. Tapping again is
  /// enough for the rest.
  static String? _undoMessage(
    IssueStatusValues before,
    IssueStatusValues after,
    IssueSnapshot snapshot,
  ) {
    if (before.isCollected && !after.isCollected) {
      return after.isWishlisted
          ? "Moved to wishlist"
          : "Removed from collection";
    }
    if (!before.isRead && after.isRead) return "Marked as read";
    if (before.isRead && !after.isRead) {
      return snapshot.isReadOnMetron
          ? "Marked as unread here. Metron keeps the read."
          : "Marked as unread";
    }
    if (before.isWishlisted && !after.isWishlisted && !after.isCollected) {
      return "Removed from wishlist";
    }
    return null;
  }

  Future<void> _undo(IssueStatusValues before, IssueSnapshot snapshot) async {
    // This may run after the panel is gone, so only use the container.
    final restored = await container
        .read(issueUndoServiceProvider)
        .restore(snapshot);
    if (!restored) {
      final controller = container.listen(
        scrobbleIssueProvider(issueId),
        (_, _) {},
      );
      await container
          .read(scrobbleIssueProvider(issueId).notifier)
          .scrobble(
            addToCollection: before.isCollected,
            markAsRead: before.isRead,
            addToWishlist: before.isWishlisted,
            rating: before.rating,
          );
      controller.close();
    }
    container.invalidate(issueMyDetailsProvider(issueId));
    if (mounted) await showSavedState();
  }

  Future<void> _toggleWishlist() async {
    if (isCollected) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Move to wishlist?"),
          content: const Text(
            "This removes the comic from your collection, along with its "
            "price, grade and notes.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text("Move"),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setWishlisted(!isWishlisted);
  }

  @override
  Widget build(BuildContext context) {
    listenToStatus();
    final colors = Theme.of(context).colorScheme;
    final enabled = widget.enabled;
    // While loading, the page still shows the previous issue.
    final showCollected = enabled && isCollected;
    final showRead = enabled && isRead;
    final rows = [
      if (showRead) ..._buildReading(context),
      if (showCollected) _buildCopy(context),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 3,
            children: [
              Expanded(
                child: ConnectedToggle(
                  stacked: true,
                  isFirst: true,
                  isLast: false,
                  label: "Collected",
                  icon: showCollected
                      ? Icons.inventory_2
                      : Icons.inventory_2_outlined,
                  isOn: showCollected,
                  onTap: enabled ? () => setCollected(!isCollected) : null,
                ),
              ),
              Expanded(
                child: ConnectedToggle(
                  stacked: true,
                  isFirst: false,
                  isLast: false,
                  label: "Read",
                  icon: showRead
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
                  isOn: showRead,
                  onTap: enabled ? () => setRead(!isRead) : null,
                ),
              ),
              Expanded(
                child: ConnectedToggle(
                  stacked: true,
                  isFirst: false,
                  isLast: true,
                  label: "Wishlist",
                  icon: enabled && isWishlisted
                      ? Icons.turned_in
                      : Icons.turned_in_not,
                  isOn: enabled && isWishlisted,
                  onColor: colors.tertiaryContainer,
                  onForeground: colors.onTertiaryContainer,
                  onTap: enabled ? _toggleWishlist : null,
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.standardDuration),
          curve: AppMotion.standard,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isNotEmpty) const VGap(8),
              for (final (i, row) in rows.indexed)
                GroupedSurface(
                  horizontalMargin: 0,
                  isFirst: i == 0,
                  isLast: i == rows.length - 1,
                  child: row,
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildReading(BuildContext context) {
    final logs =
        ref.watch(issueMyDetailsProvider(issueId)).value?.readLogs ?? const [];
    final lastRead = logs.isEmpty
        ? null
        : logs.map((log) => log.readAt).reduce((a, b) => a.isAfter(b) ? a : b);

    return [
      ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppSpacing.of(context).cover(52),
        ),
        // The stars start under the icons, and the button to clear them ends
        // over the arrows.
        child: Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.of(context).size(14),
            right: AppSpacing.of(context).size(14) - 10,
          ),
          child: RatingPicker(
            selectedRating: rating,
            enabled: true,
            onChanged: setRating,
            onReset: clearRating,
            iconSize: 40,
            inline: true,
          ),
        ),
      ),
      _DetailRow(
        icon: Icons.history,
        label: switch (logs.length) {
          0 => "Reading history",
          1 => "Read",
          final count => "Read $count times",
        },
        values: [
          if (lastRead != null) DateFormatter.comicDate(lastRead.toLocal()),
        ],
        onTap: () => showReadingHistorySheet(context, ref, issueId),
      ),
    ];
  }

  Widget _buildCopy(BuildContext context) {
    final item = ref.watch(issueMyDetailsProvider(issueId)).value?.item;
    final copy = item?.ownershipStatus == LibraryOwnershipStatus.owned
        ? item
        : null;
    final count = copy?.quantityOwned ?? 1;
    final grade = copy?.conditionGrade?.trim() ?? "";
    return _DetailRow(
      icon: Icons.library_books_outlined,
      label: count > 1 ? "My $count copies" : "My copy",
      values: [
        if (copy != null)
          switch (copy.format) {
            LibraryItemFormat.print => "Print",
            LibraryItemFormat.digital => "Digital",
            LibraryItemFormat.both => "Print and digital",
          },
        if (copy?.pricePaid case final price?) "\$${price.toStringAsFixed(2)}",
        if (grade.isNotEmpty) "Grade $grade",
      ],
      onTap: () => showEditMyDetailsSheet(context, ref, issueId),
    );
  }
}

/// A row under the switches: what it is about, the values, and an arrow.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.values,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final List<String> values;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppSpacing.of(context).cover(52),
        ),
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 24, color: colors.primary),
              const HGap(12),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Wrap(
                      spacing: 12,
                      children: [
                        for (final value in values)
                          Text(
                            value,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const HGap(8),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
