import "dart:async";

import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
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

/// Trending covers, one large and the next ones peeking in. It goes round and
/// round, moving on by itself until it is touched. The name is below so that
/// the cover stays clear.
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

  static const _coverWidth = 720;
  static const _pause = Duration(seconds: 5);

  final _controller = CarouselController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preloadAfter(_index);
  }

  @override
  void didUpdateWidget(TrendingCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries != oldWidget.entries) _preloadAfter(_index);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_pause, (_) => _showNext());
  }

  void _showNext() {
    final count = widget.entries?.length ?? 0;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final media = MediaQuery.of(context);
    if (count < 2 ||
        !_controller.hasClients ||
        media.disableAnimations ||
        media.accessibleNavigation ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        // Under another page or tab.
        !(ModalRoute.isCurrentOf(context) ?? true) ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _controller.animateToItem(
      (_controller.leadingItem + 1) % count,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOutCubicEmphasized,
    );
  }

  /// Loads the cover that comes in next, so its edge is never blank.
  void _preloadAfter(int index) {
    final entries = widget.entries;
    if (entries == null || entries.length <= _weights.length) return;
    final url = entries[(index + _weights.length) % entries.length].issue.image;
    if (url == null || url.trim().isEmpty) return;
    unawaited(
      precacheImage(
        ResizeImage.resizeIfNeeded(
          _coverWidth,
          null,
          CachedNetworkImageProvider(url),
        ),
        context,
        // The cover itself shows that it could not be loaded.
        onError: (_, _) {},
      ),
    );
  }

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
            child: Listener(
              onPointerDown: (_) => _timer?.cancel(),
              onPointerUp: (_) => _startTimer(),
              onPointerCancel: (_) => _startTimer(),
              child: CarouselView.weighted(
                controller: _controller,
                flexWeights: entries.length > 1 ? _weights : const [1],
                infinite: entries.length > 1,
                itemSnapping: true,
                enableSplash: false,
                backgroundColor: Colors.transparent,
                shape: shape,
                onIndexChanged: (index) {
                  setState(() => _index = index % entries.length);
                  _preloadAfter(_index);
                },
                children: [
                  for (final entry in entries) _cover(context, entry.issue),
                ],
              ),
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
                cacheWidth: _coverWidth,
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
