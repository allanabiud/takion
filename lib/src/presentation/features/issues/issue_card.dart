import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueCard extends ConsumerWidget {
  final int? issueId;
  final String? imageUrl;
  final String title;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double width;
  final bool? isCollected;
  final bool? isWishlisted;
  final bool? isRead;
  final String? syncStatus;
  final ItemRole? role;
  final bool compact;
  final int? seriesId;

  /// Needed to tell an upcoming issue of a subscribed series from a back issue.
  final DateTime? releaseDate;
  final String? seriesName;
  final String? issueNumber;

  const IssueCard({
    super.key,
    this.issueId,
    this.imageUrl,
    required this.title,
    this.onTap,
    this.onLongPress,
    this.width = 120,
    this.isCollected,
    this.isWishlisted,
    this.isRead,
    this.releaseDate,
    this.syncStatus,
    this.role,
    this.compact = false,
    this.seriesId,
    this.seriesName,
    this.issueNumber,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isFavorite =
        issueId != null &&
        ref.watch(favoriteIssueIdsProvider).asData?.value.contains(issueId!) ==
            true;
    final id = issueId;
    final providerStatus = id == null
        ? null
        : ref.watch(issueCollectionStatusProvider(id));
    final isPulled =
        id != null &&
        ref.watch(
          issueIsPulledProvider((
            issueId: id,
            seriesId: seriesId,
            releaseDate: releaseDate,
          )),
        );

    final effectiveIsCollected =
        providerStatus?.isCollected ?? isCollected ?? false;
    final effectiveIsWishlisted =
        providerStatus?.isWishlisted ?? isWishlisted ?? false;
    final effectiveIsRead = providerStatus?.isRead ?? isRead ?? false;
    final effectiveSyncStatus = providerStatus?.syncStatus ?? syncStatus;

    final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;
    final cacheWidth = width.isInfinite
        ? null
        : (width * devicePixelRatio).round();

    final effectiveOnLongPress =
        onLongPress ??
        (issueId != null
            ? () {
                Feedback.forLongPress(context);
                showScrobbleSheet(
                  context: context,
                  ref: ref,
                  issueId: issueId!,
                  sheetTitle: title,
                  seriesId: seriesId,
                  seriesName: seriesName,
                  issueNumber: issueNumber,
                  imageUrl: imageUrl,
                );
              }
            : null);

    return RepaintBoundary(
      child: SizedBox(
        width: width,
        child: CoverHero(
          tag: id == null ? null : "issue-cover-$id",
          imageUrl: imageUrl,
          onTap: onTap,
          builder: (context, hero, onTap) => InkWell(
            onTap: onTap,
            onLongPress: effectiveOnLongPress,
            borderRadius: BorderRadius.circular(AppRadius.cover),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                hero(
                  EntityCover(
                    imageUrl: imageUrl,
                    placeholderLabel: initials(title),
                    isFavorite: isFavorite,
                    isRead: effectiveIsRead,
                    role: role,
                    syncStatus: effectiveSyncStatus,
                    cacheWidth: cacheWidth,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: compact ? 12 : 13,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                StatusIndicatorIcons(
                  isCollected: effectiveIsCollected,
                  isRead: effectiveIsRead,
                  isPulled: isPulled,
                  isWishlisted: effectiveIsWishlisted,
                  size: compact ? 20 : 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
