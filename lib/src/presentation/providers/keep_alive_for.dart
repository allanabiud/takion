import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

extension KeepAliveFor on Ref {
  /// Keeps an auto-dispose provider for [duration] after its last listener
  /// leaves, so scrolling back to an item does not load it again.
  void keepAliveFor(Duration duration) {
    final link = keepAlive();
    Timer? timer;
    onCancel(() => timer = Timer(duration, link.close));
    onResume(() => timer?.cancel());
    onDispose(() => timer?.cancel());
  }
}
