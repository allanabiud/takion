import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/zoomable_image.dart";

@RoutePage()
class IssueCoverGalleryScreen extends StatefulWidget {
  const IssueCoverGalleryScreen({
    super.key,
    required this.imageUrls,
    this.imageLabels,
    this.imageCaptions,
    this.initialIndex = 0,
    this.title,
    this.heroTag,
  });

  final List<String> imageUrls;
  final List<String>? imageLabels;
  final List<String>? imageCaptions;
  final int initialIndex;
  final String? title;
  final String? heroTag;

  @override
  State<IssueCoverGalleryScreen> createState() =>
      _IssueCoverGalleryScreenState();
}

class _IssueCoverGalleryScreenState extends State<IssueCoverGalleryScreen> {
  late int _index = widget.initialIndex.clamp(
    0,
    widget.imageUrls.isEmpty ? 0 : widget.imageUrls.length - 1,
  );
  late final _controller = PageController(
    initialPage: _index,
    // The covers on either side show that there are more.
    viewportFraction: widget.imageUrls.length > 1 ? 0.84 : 1,
  );
  bool _isZoomed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) => _controller.animateToPage(
    index,
    duration: AppMotion.of(context, AppMotion.standardDuration),
    curve: AppMotion.standard,
  );

  String _labelForIndex(int index) {
    final labels = widget.imageLabels;
    if (labels != null &&
        index < labels.length &&
        labels[index].trim().isNotEmpty) {
      return labels[index].trim();
    }
    if (index == 0) return "Main cover";
    return "Variant $index";
  }

  String? _captionForIndex(int index) {
    final captions = widget.imageCaptions;
    if (captions != null && index < captions.length) {
      final caption = captions[index].trim();
      if (caption.isNotEmpty) return caption;
    }
    return null;
  }

  String? _priceFromCaption(int index) {
    final caption = _captionForIndex(index);
    if (caption == null) return null;
    final parts = caption.split("•");
    if (parts.length < 2) return null;
    final trailing = parts.last.trim();
    if (!trailing.startsWith("\$") || trailing.length <= 1) return null;
    return trailing;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = widget.imageUrls.length;
    final label = _labelForIndex(_index);
    final price = _priceFromCaption(_index);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title ?? "Covers",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (count > 0)
            SaveImageButton(
              imageUrl: widget.imageUrls[_index],
              name: "${widget.title ?? "issue cover"} $label",
              savedMessage: "Cover saved",
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: count,
              physics: _isZoomed ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => AnimatedOpacity(
                opacity: index == _index
                    ? 1
                    : _isZoomed
                    ? 0
                    : 0.5,
                duration: AppMotion.of(context, AppMotion.fadeDuration),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: count > 1 ? 6 : 16,
                    vertical: 16,
                  ),
                  // Whichever cover is showing flies back to the header.
                  child: HeroMode(
                    enabled: index == _index,
                    child: ZoomableImage(
                      imageUrl: widget.imageUrls[index],
                      heroTag: widget.heroTag,
                      onZoomChanged: (isZoomed) =>
                          setState(() => _isZoomed = isZoomed),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (count > 1)
            _Thumbnails(
              imageUrls: widget.imageUrls,
              labelOf: _labelForIndex,
              selected: _index,
              onSelected: _goTo,
            ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Material(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.group),
              child: SpacedPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Row(
                  spacing: 16,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (count > 1)
                            Text(
                              "${_index + 1} of $count",
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (price != null)
                      Text(
                        price,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// All covers in a row, with the one that is showing marked.
class _Thumbnails extends StatefulWidget {
  const _Thumbnails({
    required this.imageUrls,
    required this.labelOf,
    required this.selected,
    required this.onSelected,
  });

  final List<String> imageUrls;
  final String Function(int index) labelOf;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  State<_Thumbnails> createState() => _ThumbnailsState();
}

class _ThumbnailsState extends State<_Thumbnails> {
  static const double _width = 46;
  static const double _gap = 8;

  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Thumbnails old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _showSelected();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showSelected() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final center = 16 + widget.selected * (_width + _gap) + _width / 2;
    _scroll.animateTo(
      (center - position.viewportDimension / 2).clamp(
        0,
        position.maxScrollExtent,
      ),
      duration: AppMotion.of(context, AppMotion.standardDuration),
      curve: AppMotion.standard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      heightFactor: 1,
      child: SizedBox(
        height: _width * 1.5 + 8,
        child: ListView.separated(
          controller: _scroll,
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: widget.imageUrls.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (context, index) {
            final isSelected = index == widget.selected;
            return Semantics(
              button: true,
              selected: isSelected,
              label: widget.labelOf(index),
              excludeSemantics: true,
              onTap: () => widget.onSelected(index),
              child: GestureDetector(
                onTap: () => widget.onSelected(index),
                child: AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.fadeDuration),
                  width: _width,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.smallCover),
                    border: Border.all(
                      color: colors.primary.withValues(
                        alpha: isSelected ? 1 : 0,
                      ),
                      width: 2,
                    ),
                  ),
                  child: EntityCover(
                    imageUrl: widget.imageUrls[index],
                    borderRadius: AppRadius.inner,
                    cacheWidth: 140,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
