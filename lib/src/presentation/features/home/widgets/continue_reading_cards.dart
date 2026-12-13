import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/continue_reading_provider.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// The next comic of each series being read, with how far along it is.
class ContinueReadingCards extends ConsumerWidget {
  const ContinueReadingCards({super.key, required this.suggestions});

  final List<ContinueReadingSuggestion> suggestions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = MediaQuery.sizeOf(context).width;
    // The next card shows at the edge when there is one.
    final spacing = AppSpacing.of(context);
    final width = suggestions.length > 1
        ? spacing.cover(screen - 56)
        : screen - 2 * spacing.size(16);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: context.spaced(const EdgeInsets.symmetric(horizontal: 16)),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing.size(8),
          children: [
            for (final suggestion in suggestions)
              SizedBox(
                key: ValueKey(suggestion.seriesId),
                width: width,
                child: _ContinueReadingCard(suggestion),
              ),
          ],
        ),
      ),
    );
  }
}

class _ContinueReadingCard extends ConsumerWidget {
  const _ContinueReadingCard(this.suggestion);

  final ContinueReadingSuggestion suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final issue = suggestion.issue;
    final id = issue.id;
    final storedImage = issue.image?.trim() ?? "";
    final image = storedImage.isNotEmpty || id == null
        ? storedImage
        : ref
                  .watch(
                    issueCoverImageProvider((
                      issueId: id,
                      seriesId: suggestion.seriesId,
                    )),
                  )
                  .value ??
              "";
    // The request for a missing cover also brings in the number of issues.
    final total =
        suggestion.issueCount ??
        ref.watch(cachedSeriesIssueCountProvider(suggestion.seriesId)).value ??
        0;
    final split = splitIssueTitle(issue.displayTitle);
    final hasTotal = total > 0 && total >= suggestion.readCount;

    return CoverHero(
      tag: id == null ? null : "issue-cover-$id",
      imageUrl: image,
      onTap: id == null
          ? null
          : () => context.pushRoute(
              IssueDetailsRoute(issueId: id, initialImageUrl: image),
            ),
      builder: (context, hero, onTap) => Material(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: id == null
              ? null
              : () {
                  Feedback.forLongPress(context);
                  showScrobbleSheet(
                    context: context,
                    ref: ref,
                    issueId: id,
                    sheetTitle: issue.displayTitle,
                    seriesId: issue.series?.id,
                    seriesName: issue.series?.name,
                    issueNumber: issue.number,
                    imageUrl: image,
                    releaseDate: issue.storeDate ?? issue.coverDate,
                  );
                },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: AppSpacing.of(context).cover(100),
                child: hero(
                  EntityCover(
                    imageUrl: image,
                    placeholderLabel: coverLabel(issue.displayTitle),
                    corners: CoverRow.comicCorners,
                  ),
                ),
              ),
              Expanded(
                child: SpacedPadding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        split.name.isEmpty ? split.number : split.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (split.name.isNotEmpty)
                        Text(
                          split.number,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      const VGap(8),
                      if (hasTotal)
                        SpinesWithCount(
                          total: total,
                          read: suggestion.readCount,
                          height: 20,
                        )
                      else
                        ComicSpines(
                          total: suggestion.readCount,
                          read: suggestion.readCount,
                          height: 20,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
