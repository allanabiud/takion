import "dart:io";

import "package:cached_network_image/cached_network_image.dart";
import "package:dio/dio.dart";
import "package:gal/gal.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";
import "package:permission_handler/permission_handler.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

/// A full-size picture. Pinch or double-tap to zoom.
class ZoomableImage extends StatefulWidget {
  const ZoomableImage({
    super.key,
    required this.imageUrl,
    this.heroTag,
    this.onZoomChanged,
  });

  final String imageUrl;
  final String? heroTag;

  /// Tells a pager to stay put while the picture is being moved around.
  final ValueChanged<bool>? onZoomChanged;

  @override
  State<ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<ZoomableImage>
    with SingleTickerProviderStateMixin {
  static const _doubleTapScale = 2.5;

  final _transform = TransformationController();
  late final _controller = AnimationController(vsync: this)
    ..addListener(() => _transform.value = _zoom!.value);
  Animation<Matrix4>? _zoom;
  Offset _tapPosition = Offset.zero;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformed);
  }

  @override
  void dispose() {
    _controller.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _onTransformed() {
    final isZoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (isZoomed == _isZoomed) return;
    setState(() => _isZoomed = isZoomed);
    widget.onZoomChanged?.call(isZoomed);
  }

  void _toggleZoom() {
    final end = _isZoomed
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(
              -_tapPosition.dx * (_doubleTapScale - 1),
              -_tapPosition.dy * (_doubleTapScale - 1),
              0,
              1,
            )
            ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1));
    _zoom = Matrix4Tween(
      begin: _transform.value,
      end: end,
    ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.standard));
    _controller
      ..duration = AppMotion.of(context, AppMotion.standardDuration)
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final image = CachedNetworkImage(
      imageUrl: widget.imageUrl,
      fit: BoxFit.contain,
      // Sharp enough to read once zoomed in.
      memCacheWidth: 1440,
      placeholder: (_, _) => const Center(child: StarLoader()),
      errorWidget: (_, _, _) => const Center(
        child: Icon(
          Icons.broken_image_outlined,
          size: 48,
          semanticLabel: "This picture could not be loaded",
        ),
      ),
    );
    final heroTag = widget.heroTag;
    return GestureDetector(
      onDoubleTapDown: (details) => _tapPosition = details.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: 5,
        // A zoomed picture may use the whole page.
        clipBehavior: Clip.none,
        panEnabled: _isZoomed,
        child: SizedBox.expand(
          child: heroTag == null
              ? image
              : Hero(
                  tag: heroTag,
                  transitionOnUserGestures: true,
                  // The smaller cover is cropped to fit, which would look
                  // zoomed in when stretched to this size.
                  flightShuttleBuilder: (_, _, _, _, _) => image,
                  child: image,
                ),
        ),
      ),
    );
  }
}

/// Saves a picture to the phone's gallery.
class SaveImageButton extends StatefulWidget {
  const SaveImageButton({
    super.key,
    required this.imageUrl,
    required this.name,
    this.savedMessage = "Image saved",
  });

  final String imageUrl;

  /// What the file is called, without its extension.
  final String name;
  final String savedMessage;

  @override
  State<SaveImageButton> createState() => _SaveImageButtonState();
}

class _SaveImageButtonState extends State<SaveImageButton> {
  final _dio = Dio();
  bool _isSaving = false;

  @override
  void dispose() {
    _dio.close(force: true);
    super.dispose();
  }

  String get _fileName {
    final name = widget.name
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9]+"), "_")
        .replaceAll(RegExp(r"^_+|_+$"), "");
    final extension = RegExp(
      r"\.([a-z0-9]{1,5})$",
    ).firstMatch(Uri.tryParse(widget.imageUrl)?.path.toLowerCase() ?? "")?[1];
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return "${name.isEmpty ? "" : "${name}_"}$timestamp.${extension ?? "jpg"}";
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final status = await Permission.storage.request();
      if (status.isPermanentlyDenied) {
        if (!mounted) return;
        TakionAlerts.error(
          context,
          "Takion needs the storage permission to save pictures. You can turn "
          "it on in settings.",
        );
        await openAppSettings();
        return;
      }
      if (!await Gal.hasPermission()) {
        await Gal.requestPermission();
      }

      final file = File("${(await getTemporaryDirectory()).path}/$_fileName");
      await _dio.download(widget.imageUrl, file.path);
      await Gal.putImage(file.path, album: "Takion");
      if (await file.exists()) await file.delete();
      if (mounted) TakionAlerts.success(context, widget.savedMessage);
    } catch (error) {
      if (!mounted) return;
      TakionAlerts.safeError(
        context,
        error,
        userMessage: "Could not save the picture",
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: "Save to this phone",
      onPressed: _isSaving ? null : _save,
      icon: _isSaving
          ? const StarLoader.small()
          : const Icon(Icons.download_outlined),
    );
  }
}
