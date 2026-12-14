import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/providers/issue_details_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueListTile extends ConsumerWidget {
  final IssueList issue;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isFirst;
  final bool isLast;
  final bool? isCollected;
  final bool? isRead;
  final int? rating;
  final String? syncStatus;
  final bool selected;
  final double horizontalPadding;
  final ItemRole? role;
  final bool allowRemoteHydration;
  final Widget? trailing;

  /// In place of the release date.
  final String? dateLabel;

  /// Off on a series' own pages, where only the numbers differ.
  final bool showSeries;

  const IssueListTile({
    super.key,
    required this.issue,
    this.onTap,
    this.onLongPress,
    this.isFirst = false,
    this.isLast = false,
    this.isCollected,
    this.isRead,
    this.rating,
    this.syncStatus,
    this.selected = false,
    this.horizontalPadding = 16,
    this.role,
    this.allowRemoteHydration = true,
    this.trailing,
    this.dateLabel,
    this.showSeries = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hydrate if data is incomplete
    final isHydrationNeeded =
        allowRemoteHydration &&
        issue.id != null &&
        (issue.name.isEmpty || issue.name == "Unknown");
    final hydratedIssueAsync = isHydrationNeeded
        ? ref.watch(issueDetailsProvider(issue.id!))
        : null;

    final bool isHydrating = hydratedIssueAsync?.isLoading == true;
    final IssueDetails? hydratedIssue = hydratedIssueAsync?.value;
    final String effectiveName = hydratedIssue != null
        ? (hydratedIssue.title?.isNotEmpty == true
              ? hydratedIssue.title!
              : (hydratedIssue.series?.name ?? issue.name))
        : issue.name;

    final IssueList effectiveIssue = hydratedIssue != null
        ? IssueList(
            id: hydratedIssue.id,
            name: effectiveName,
            number: hydratedIssue.number,
            series: hydratedIssue.series == null
                ? null
                : Series(
                    id: hydratedIssue.series!.id,
                    name: hydratedIssue.series!.name,
                    volume: hydratedIssue.series!.volume,
                    yearBegan: hydratedIssue.series!.yearBegan,
                  ),
            coverDate: hydratedIssue.coverDate,
            storeDate: hydratedIssue.storeDate,
            image: hydratedIssue.image ?? issue.image,
            modified: hydratedIssue.modified,
          )
        : issue;

    final cover = watchIssueCover(
      ref,
      known: effectiveIssue.image,
      issueId: effectiveIssue.id,
      seriesId: effectiveIssue.series?.id,
    );

    final effectiveOnTap =
        onTap ??
        (effectiveIssue.id == null
            ? null
            : () {
                context.pushRoute(
                  IssueDetailsRoute(
                    issueId: effectiveIssue.id!,
                    initialImageUrl: cover,
                  ),
                );
              });

    final issueTitle =
        effectiveIssue.name.contains("#${effectiveIssue.number}") ||
            effectiveIssue.number.isEmpty
        ? effectiveIssue.name
        : "${effectiveIssue.name} #${effectiveIssue.number}";
    final effectiveOnLongPress =
        onLongPress ??
        (effectiveIssue.id != null
            ? () => showScrobbleSheet(
                context: context,
                ref: ref,
                issueId: effectiveIssue.id!,
                sheetTitle: issueTitle,
                seriesId: effectiveIssue.series?.id,
                releaseDate:
                    effectiveIssue.storeDate ?? effectiveIssue.coverDate,
                seriesName: effectiveIssue.series?.name,
                issueNumber: effectiveIssue.number,
                imageUrl: cover,
              )
            : null);

    final providerStatus = ref.watch(
      issueCollectionStatusProvider(effectiveIssue.id ?? 0),
    );

    final effectiveIsCollected =
        providerStatus?.isCollected ?? isCollected ?? false;
    final effectiveIsWishlisted = providerStatus?.isWishlisted ?? false;
    final effectiveIsRead = providerStatus?.isRead ?? isRead ?? false;
    final effectiveRating = providerStatus?.rating ?? rating;
    final effectiveSyncStatus = providerStatus?.syncStatus ?? syncStatus;
    final effectiveStoreDate =
        effectiveIssue.storeDate ?? effectiveIssue.coverDate;
    final isPulled =
        effectiveIssue.id != null &&
        ref.watch(
          issueIsPulledProvider((
            issueId: effectiveIssue.id!,
            seriesId: effectiveIssue.series?.id,
            releaseDate: effectiveStoreDate,
          )),
        );
    final showRoleBadge = role != null && role != ItemRole.standard;
    final isFavorite =
        effectiveIssue.id != null &&
        ref
                .watch(favoriteIssueIdsProvider)
                .asData
                ?.value
                .contains(effectiveIssue.id!) ==
            true;

    if (isHydrating) {
      return CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        horizontalMargin: horizontalPadding,
        coverWidth: CoverRow.comicWidthOf(context),
        cover: const SkeletonBox(borderRadius: 0),
        title: "",
        children: const [SkeletonBox(height: 14, width: 140, borderRadius: 4)],
      );
    }

    final theme = Theme.of(context);
    final ink = selected ? theme.colorScheme.onPrimaryContainer : null;
    final split = splitIssueTitle(issueTitle);
    final (name, number) = split.name.isEmpty
        ? (split.number, "")
        : split.number.isNotEmpty && !showSeries
        ? ("", split.number)
        : (split.name, split.number);
    final when =
        dateLabel ??
        (effectiveStoreDate == null
            ? ""
            : DateFormatter.comicDate(effectiveStoreDate));

    return CoverHero(
      tag: effectiveIssue.id == null
          ? null
          : "issue-cover-${effectiveIssue.id}",
      imageUrl: cover,
      onTap: effectiveOnTap,
      builder: (context, hero, onTap) => CoverRow(
        isFirst: isFirst,
        isLast: isLast,
        selected: selected,
        horizontalMargin: horizontalPadding,
        onTap: onTap,
        onLongPress: effectiveOnLongPress,
        coverWidth: CoverRow.comicWidthOf(context),
        cover: hero(
          EntityCover(
            imageUrl: cover,
            placeholderLabel: coverLabel(issueTitle),
            corners: CoverRow.comicCorners,
            cacheWidth: 240,
            iconSize: 22,
            isFavorite: isFavorite,
            syncStatus: effectiveSyncStatus,
          ),
        ),
        title: name,
        titleMaxLines: 2,
        trailing: trailing,
        footer: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                when,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ink ?? theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            StatusIndicatorIcons(
              isCollected: effectiveIsCollected,
              isRead: effectiveIsRead,
              isPulled: isPulled,
              isWishlisted: effectiveIsWishlisted,
              alignEnd: true,
              size: 26,
            ),
          ],
        ),
        children: [
          if (number.isNotEmpty || showRoleBadge || (effectiveRating ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      number,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: ink ?? theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  if (showRoleBadge)
                    RoleBadge(role: role!)
                  else if ((effectiveRating ?? 0) > 0)
                    _Stars(rating: effectiveRating!, selected: selected),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, required this.selected});

  final int rating;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: "Rated $rating of 5",
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Icon(
                i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 17,
                color: selected ? colors.onPrimaryContainer : colors.primary,
              ),
          ],
        ),
      ),
    );
  }
}
