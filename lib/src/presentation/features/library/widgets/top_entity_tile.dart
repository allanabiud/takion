import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// What a [TopEntityTile] ranks, which decides its picture and page.
enum TopEntityKind { character, creator, series, publisher }

/// One of the tops of a period: its picture, name and count, and a tap opens
/// its page. The picture is the stored one and fills in once it is known.
class TopEntityTile extends ConsumerWidget {
  final int index;
  final EntityStat entity;
  final TopEntityKind kind;
  final bool isLast;

  const TopEntityTile({
    super.key,
    required this.index,
    required this.entity,
    required this.kind,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final id = entity.id;
    final image = switch (kind) {
      TopEntityKind.character => ref.watch(characterImageStreamProvider(id)),
      TopEntityKind.creator => ref.watch(creatorImageStreamProvider(id)),
      // Asks Metron through [SeriesCoverFetcher] when none is stored.
      TopEntityKind.series => ref.watch(seriesCoverImageProvider(id)),
      TopEntityKind.publisher => ref.watch(publisherImageStreamProvider(id)),
    }.asData?.value;
    final fillsSide =
        kind == TopEntityKind.series || kind == TopEntityKind.publisher;

    return CoverRow(
      isFirst: index == 0,
      isLast: isLast,
      onTap: () => context.pushRoute(switch (kind) {
        TopEntityKind.character => CharacterDetailsRoute(characterId: id),
        TopEntityKind.creator => CreatorDetailsRoute(creatorId: id),
        TopEntityKind.series => SeriesDetailsRoute(seriesId: id),
        TopEntityKind.publisher => PublisherDetailsRoute(publisherId: id),
      }),
      coverWidth: fillsSide ? CoverRow.comicWidthOf(context) * 0.75 : null,
      cover: switch (kind) {
        TopEntityKind.series => EntityCover(
          imageUrl: image,
          placeholderLabel: initials(entity.name),
          placeholderIcon: Icons.collections_bookmark_outlined,
          corners: CoverRow.comicCorners,
          cacheWidth: 200,
        ),
        TopEntityKind.publisher => _PublisherLogo(
          url: image,
          placeholderLabel: initials(entity.name),
        ),
        _ => EntityCover(
          imageUrl: image,
          placeholderLabel: initials(entity.name),
          width: 48,
          height: 48,
          aspectRatio: 1,
          iconSize: 16,
          circular: true,
          alignment: Alignment.topCenter,
        ),
      },
      title: entity.name,
      titleMaxLines: 2,
      trailing: SpacedPadding(
        padding: const EdgeInsets.only(right: 6),
        child: AnimatedCounterText(
          value: entity.count,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Metron's publisher pictures come in any shape. A tall one fills the side of
/// the row like a cover; a wide one is shown whole on a tint rather than cut.
class _PublisherLogo extends StatefulWidget {
  const _PublisherLogo({required this.url, required this.placeholderLabel});

  final String? url;
  final String placeholderLabel;

  @override
  State<_PublisherLogo> createState() => _PublisherLogoState();
}

class _PublisherLogoState extends State<_PublisherLogo> {
  /// Kept for the session, so a logo seen before does not change its fit.
  static final _isTall = <String, bool>{};
  static const _cacheWidth = 300;

  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(_PublisherLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _measure();
  }

  void _measure() {
    _stopMeasuring();
    final url = widget.url;
    if (url == null || url.isEmpty || _isTall.containsKey(url)) return;
    final listener = ImageStreamListener((info, _) {
      _isTall[url] = info.image.height > info.image.width;
      info.dispose();
      _stopMeasuring();
      if (mounted) setState(() {});
    }, onError: (_, _) => _stopMeasuring());
    _listener = listener;
    _stream = CachedNetworkImageProvider(url).resolve(ImageConfiguration.empty)
      ..addListener(listener);
  }

  void _stopMeasuring() {
    if (_listener case final listener?) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stopMeasuring();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTall = _isTall[widget.url];
    return ClipRRect(
      borderRadius: CoverRow.comicCorners,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: EntityCover(
          // Its initials until its shape is known, so it never changes fit.
          imageUrl: isTall == null ? null : widget.url,
          placeholderLabel: widget.placeholderLabel,
          placeholderIcon: Icons.business_outlined,
          corners: CoverRow.comicCorners,
          fit: isTall ?? false ? BoxFit.cover : BoxFit.contain,
          cacheWidth: _cacheWidth,
        ),
      ),
    );
  }
}
