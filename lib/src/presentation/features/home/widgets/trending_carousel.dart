import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/home/providers/home_trending_provider.dart";
import "package:takion/src/presentation/features/issues/scrobble_sheet.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Trending covers, one large and the next ones peeking in. It only moves when
/// swiped, and the name is below so that the cover stays clear.
class TrendingCarousel extends ConsumerStatefulWidget {
  const TrendingCarousel({
    super.key,
    required List<HomeTrendingEntry> this.entries,
  });

  const TrendingCarousel.loading({super.key}) : entries = null;

  final List<HomeTrendingEntry>? entries;

  @override
  ConsumerState<TrendingCarousel> createState() => _TrendingCarouselState();
}

class _TrendingCarouselState extends ConsumerState<TrendingCarousel> {
  static const _weights = [6, 2, 1];

  int _index = 0;

  void _openStatus(IssueList issue) => showScrobbleSheet(
    context: context,
    ref: ref,
    issueId: issue.id!,
    sheetTitle: issue.displayTitle,
    seriesId: issue.series?.id,
    seriesName: issue.series?.name,
    issueNumber: issue.number,
    imageUrl: issue.image,
    releaseDate: issue.storeDate ?? issue.coverDate,
  );

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    // As tall as a cover that fills the large place.
    final width = MediaQuery.sizeOf(context).width - 24;
    final height = (width * 6 / 9 * 1.35).clamp(220.0, 420.0);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
    );

    if (entries == null) {
      return ShimmerWidget(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: height,
                child: Row(
                  spacing: 8,
                  children: [
                    for (final weight in _weights)
                      Expanded(
                        flex: weight,
                        child: SkeletonBox(
                          height: height,
                          borderRadius: AppRadius.card,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SkeletonBox(width: 180, height: 16),
              const SizedBox(height: 10),
              const SkeletonBox(width: 110, height: 12),
            ],
          ),
        ),
      );
    }

    final index = _index.clamp(0, entries.length - 1);
    final entry = entries[index];

    return Column(
      children: [
        SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: CarouselView.weighted(
              flexWeights: _weights,
              itemSnapping: true,
              enableSplash: false,
              backgroundColor: Colors.transparent,
              shape: shape,
              onIndexChanged: (index) => setState(() => _index = index),
              children: [
                for (final entry in entries) _cover(context, entry.issue),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.of(context, AppMotion.fadeDuration),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: _Caption(
                    key: ValueKey(entry.issue.id),
                    title: entry.issue.displayTitle,
                    reason: entry.reason,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                tooltip: "Set status",
                icon: const Icon(Icons.add),
                onPressed: entry.issue.id == null
                    ? null
                    : () => _openStatus(entry.issue),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cover(BuildContext context, IssueList issue) {
    final id = issue.id;
    return Semantics(
      button: true,
      label: issue.displayTitle,
      child: CoverHero(
        tag: id == null ? null : "issue-cover-$id",
        imageUrl: issue.image,
        onTap: id == null
            ? null
            : () => context.pushRoute(
                IssueDetailsRoute(issueId: id, initialImageUrl: issue.image),
              ),
        builder: (context, hero, onTap) => GestureDetector(
          onTap: onTap,
          onLongPress: id == null
              ? null
              : () {
                  Feedback.forLongPress(context);
                  _openStatus(issue);
                },
          child: hero(
            SizedBox.expand(
              child: EntityCover(
                imageUrl: issue.image,
                placeholderLabel: initials(issue.displayTitle),
                width: double.infinity,
                height: double.infinity,
                borderRadius: 0,
                cacheWidth: 720,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({super.key, required this.title, required this.reason});

  final String title;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          // One height for every name, so the page stays still.
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          reason,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
