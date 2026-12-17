import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/core/network/metron_account_service.dart";
import "package:takion/src/presentation/features/onboarding/widgets/metron_info_page.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _MockAccountService extends Mock implements MetronAccountService {}

void main() {
  late _MockAccountService service;

  setUp(() {
    service = _MockAccountService();
    when(() => service.connect(any())).thenAnswer((_) async => false);
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metronAccountServiceProvider.overrideWithValue(service),
          metronConnectionProvider.overrideWith((ref) async => false),
          connectivityStatusProvider.overrideWith(
            (ref) => Stream.value(AppConnectivityStatus.online),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: MetronInfoPage(onContinue: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("never sends a token again that Metron has refused", (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.enterText(find.byType(TextField), "wrong");
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text("Connect"));
      await tester.pumpAndSettle();
    }

    expect(
      find.textContaining("Metron does not know this token"),
      findsOneWidget,
    );
    verify(() => service.connect("wrong")).called(1);
  });

  testWidgets("sends nothing without a token", (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text("Connect"));
    await tester.pumpAndSettle();

    expect(find.text("Paste your API token first."), findsOneWidget);
    verifyNever(() => service.connect(any()));
  });

  testWidgets("pastes the token from the clipboard", (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == "Clipboard.getData" ? {"text": " token \n"} : null,
    );
    await pumpPage(tester);
    await tester.ensureVisible(find.text("Paste"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Paste"));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, "token");
  });
}
