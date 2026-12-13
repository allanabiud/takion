import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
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
  late final _controller = PageController(initialPage: _index);
  bool _isZoomed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.all(16),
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
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Material(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.group),
              child: Padding(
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
