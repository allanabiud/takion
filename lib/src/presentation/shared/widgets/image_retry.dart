import "dart:async";

import "package:material_ui/material_ui.dart";

/// Builds a picture from the network again a few seconds after it failed, as
/// one slow answer should not leave a cover empty until the page is reopened.
class ImageRetry extends StatefulWidget {
  const ImageRetry({super.key, required this.url, required this.builder});

  final String url;

  /// Use `attempt` in the picture's key, and call `onFailed` when it fails.
  final Widget Function(
    BuildContext context,
    int attempt,
    VoidCallback onFailed,
  )
  builder;

  static const _delays = [Duration(seconds: 3), Duration(seconds: 15)];

  @override
  State<ImageRetry> createState() => _ImageRetryState();
}

class _ImageRetryState extends State<ImageRetry> {
  int _attempt = 0;
  Timer? _timer;

  @override
  void didUpdateWidget(ImageRetry old) {
    super.didUpdateWidget(old);
    if (old.url == widget.url) return;
    _timer?.cancel();
    _timer = null;
    _attempt = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onFailed() {
    if (_timer != null || _attempt >= ImageRetry._delays.length) return;
    _timer = Timer(ImageRetry._delays[_attempt], () {
      _timer = null;
      setState(() => _attempt++);
    });
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _attempt, _onFailed);
}
