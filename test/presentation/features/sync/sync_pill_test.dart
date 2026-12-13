import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/features/sync/sync_pill.dart";

final _state = NotifierProvider<_State, SyncSummary>(_State.new);

class _State extends Notifier<SyncSummary> {
  @override
  SyncSummary build() => _summary("Synced");

  void show(SyncSummary summary) => state = summary;
}

SyncSummary _summary(
  String label, {
  bool isBusy = false,
  bool needsAttention = false,
}) => (
  icon: isBusy ? null : Icons.cloud_done_outlined,
  label: label,
  detail: label,
  isBusy: isBusy,
  needsAttention: needsAttention,
  progress: null,
);

void main() {
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, {AppSpacing? spacing}) async {
    container = ProviderContainer(
      overrides: [syncSummaryProvider.overrideWith((ref) => ref.watch(_state))],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(extensions: [?spacing]),
          home: Scaffold(appBar: AppBar(actions: const [SyncPill()])),
        ),
      ),
    );
  }

  double width(WidgetTester tester) => tester
      .getSize(
        find.descendant(
          of: find.byType(SyncPill),
          matching: find.byType(InkWell),
        ),
      )
      .width;

  Future<void> show(WidgetTester tester, SyncSummary summary) async {
    container.read(_state.notifier).show(summary);
    await tester.pump();
    await tester.pump();
    // The star of a running sync never settles.
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("the icon is in the middle, also in compact with large text", (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pump(tester, spacing: AppSpacing.compact);
    final pill = tester.getRect(
      find.descendant(
        of: find.byType(SyncPill),
        matching: find.byType(InkWell),
      ),
    );
    expect(pill.size, const Size.square(40));
    expect(tester.getCenter(find.byType(Icon)), pill.center);
  });

  testWidgets("shows its label for a while after a sync, then only an icon", (
    tester,
  ) async {
    await pump(tester);
    final compact = width(tester);
    expect(compact, lessThan(48));

    await show(tester, _summary("Syncing", isBusy: true));
    expect(width(tester), greaterThan(compact * 2));
    await tester.pump(SyncPill.labelTime * 2);
    await tester.pump(const Duration(seconds: 1));
    expect(width(tester), greaterThan(compact * 2));

    await show(tester, _summary("Synced"));
    expect(width(tester), greaterThan(compact * 2));
    await tester.pump(SyncPill.labelTime);
    await tester.pumpAndSettle();
    expect(width(tester), compact);
  });

  testWidgets("keeps its label while something needs attention", (
    tester,
  ) async {
    await pump(tester);
    final compact = width(tester);
    await show(tester, _summary("Offline", needsAttention: true));
    await tester.pump(SyncPill.labelTime * 3);
    await tester.pumpAndSettle();
    expect(width(tester), greaterThan(compact * 2));
  });
}
