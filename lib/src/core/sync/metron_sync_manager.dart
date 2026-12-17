import "dart:async";

import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/core/sync/sync_engine.dart";

/// What the UI uses to start Metron syncs and follow them.
class MetronSyncManager {
  MetronSyncManager({required SyncEngine syncEngine})
    : _syncEngine = syncEngine {
    _engineSub = _syncEngine.stateStream.listen(_stateController.add);
  }

  final SyncEngine _syncEngine;
  final StreamController<MetronSyncState> _stateController =
      StreamController<MetronSyncState>.broadcast();
  late final StreamSubscription<MetronSyncState> _engineSub;

  MetronSyncState get currentState => _syncEngine.currentState;

  /// The current state, then every change.
  Stream<MetronSyncState> get stateStream {
    final controller = StreamController<MetronSyncState>(sync: true);
    controller.add(currentState);
    final sub = _stateController.stream.listen(
      controller.add,
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.onCancel = () {
      sub.cancel();
      controller.close();
    };
    return controller.stream;
  }

  /// Schedules a debounced background sync.
  void scheduleSync({
    Duration debounce = const Duration(seconds: 3),
    String reason = "scheduled",
  }) {
    _syncEngine.scheduleSync(
      debounce: debounce,
      reason: reason,
      pull: SyncPull.ifStale,
    );
  }

  /// Set [automatic] when the user did not ask for the sync, so lists that
  /// were just fetched are not fetched again.
  Future<MetronSyncState> syncAll({
    bool forceFullSync = false,
    bool automatic = false,
  }) async {
    Future<void> run() => _syncEngine.requestSync(
      reason: automatic ? "automatic" : "manual",
      // Asking for a sync is also saying that nothing needs to be undone.
      sendHeld: !automatic || forceFullSync,
      forceFullSync: forceFullSync,
      pull: automatic && !forceFullSync ? SyncPull.ifStale : SyncPull.always,
    );
    // An automatic sync gives way to the pages the user opens, and leaves
    // them part of Metron's requests each minute.
    if (automatic) {
      await runZoned(run, zoneValues: {backgroundZoneKey: true});
    } else {
      await run();
    }
    return _syncEngine.currentState;
  }

  void dispose() {
    _engineSub.cancel();
    _stateController.close();
  }
}
