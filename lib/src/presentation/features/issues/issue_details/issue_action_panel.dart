import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/commands/command_services.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/theme/app_motion.dart";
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
                      ? Icons.bookmark_added
                      : Icons.bookmark_added_outlined,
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
              if (showRead || showCollected) const SizedBox(height: 8),
              if (showRead) _buildReading(context, isLast: !showCollected),
              if (showCollected) _buildCopy(context, isFirst: !showRead),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReading(BuildContext context, {required bool isLast}) {
    final logs =
        ref.watch(issueMyDetailsProvider(issueId)).value?.readLogs ?? const [];
    final lastRead = logs.isEmpty
        ? null
        : logs.map((log) => log.readAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final date = lastRead == null
        ? "Reading history"
        : "Read ${DateFormatter.comicDate(lastRead.toLocal())}";

    return GroupedSurface(
      horizontalMargin: 0,
      isFirst: true,
      isLast: isLast,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RatingPicker(
              selectedRating: rating,
              enabled: true,
              onChanged: setRating,
              onReset: clearRating,
              iconSize: 36,
              inline: true,
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () => showReadingHistorySheet(context, ref, issueId),
              child: Text(
                logs.length > 1 ? "$date (${logs.length}×)" : date,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCopy(BuildContext context, {required bool isFirst}) {
    final theme = Theme.of(context);
    final item = ref.watch(issueMyDetailsProvider(issueId)).value?.item;
    final isOwned = item?.ownershipStatus == LibraryOwnershipStatus.owned;

    return GroupedSurface(
      horizontalMargin: 0,
      isFirst: isFirst,
      isLast: true,
      onTap: () => showEditMyDetailsSheet(context, ref, issueId),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(
                Icons.library_books_outlined,
                size: 22,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isOwned ? _describeCopy(item!) : "My details",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _describeCopy(LibraryItem item) {
    final count = item.quantityOwned;
    final grade = item.conditionGrade?.trim() ?? "";
    return [
      count == 1 ? "1 copy" : "$count copies",
      switch (item.format) {
        LibraryItemFormat.print => "Print",
        LibraryItemFormat.digital => "Digital",
        LibraryItemFormat.both => "Print and digital",
      },
      if (item.pricePaid case final price?) "\$${price.toStringAsFixed(2)}",
      if (grade.isNotEmpty) "Grade $grade",
    ].join(" · ");
  }
}
