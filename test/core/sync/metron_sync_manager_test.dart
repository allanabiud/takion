import "dart:async";

import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/core/sync/metron_sync_manager.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/core/sync/sync_engine.dart";

class _MockSyncEngine extends Mock implements SyncEngine {}

void main() {
  setUpAll(() => registerFallbackValue(SyncPull.none));

  late _MockSyncEngine engine;
  late MetronSyncManager manager;
  late List<bool> inBackground;

  setUp(() {
    engine = _MockSyncEngine();
    inBackground = [];
    when(() => engine.stateStream).thenAnswer((_) => const Stream.empty());
    when(() => engine.currentState).thenReturn(const MetronSyncState());
    when(
      () => engine.requestSync(
        reason: any(named: "reason"),
        sendHeld: any(named: "sendHeld"),
        forceFullSync: any(named: "forceFullSync"),
        pull: any(named: "pull"),
      ),
    ).thenAnswer((_) async {
      inBackground.add(Zone.current[backgroundZoneKey] == true);
      throw StateError("not needed");
    });
    manager = MetronSyncManager(syncEngine: engine);
  });

  tearDown(() => manager.dispose());

  test("an automatic sync gives way to what the user opens", () async {
    await expectLater(manager.syncAll(automatic: true), throwsStateError);
    await expectLater(manager.syncAll(), throwsStateError);
    expect(inBackground, [true, false]);
  });
}
