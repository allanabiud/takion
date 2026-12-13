import "package:auto_route/auto_route.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/zoomable_image.dart";

@RoutePage()
class ImagePreviewScreen extends StatelessWidget {
  const ImagePreviewScreen({
    super.key,
    required this.imageUrl,
    this.title,
    this.heroTag,
  });

  final String imageUrl;
  final String? title;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: title == null
            ? null
            : Text(
                title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white),
              ),
        actions: [
          SaveImageButton(imageUrl: imageUrl, name: title ?? "image"),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ZoomableImage(imageUrl: imageUrl, heroTag: heroTag),
      ),
    );
  }
}
