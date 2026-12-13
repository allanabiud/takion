import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/app_failure.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/star_loader.dart";

void main() {
  group("AsyncStatePanel", () {
    testWidgets("renders loading state with message", (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AsyncStatePanel.loading(message: "Loading issues..."),
          ),
        ),
      );

      expect(find.byType(StarLoader), findsOneWidget);
      expect(find.text("Loading issues..."), findsOneWidget);
    });

    testWidgets("renders NetworkFailure correctly", (tester) async {
      var retryCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsyncStatePanel.fromFailure(
              failure: const NetworkFailure(),
              onRetry: () => retryCalled = true,
            ),
          ),
        ),
      );

      expect(find.text("No connection"), findsOneWidget);
      expect(
        find.text("Check your internet connection and try again."),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.wifi_off_outlined), findsOneWidget);

      await tester.tap(find.text("Retry"));
      expect(retryCalled, isTrue);
    });

    testWidgets("says when pages can be opened again", (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsyncStatePanel.fromFailure(
              failure: const RateLimitFailure(retryIn: Duration(seconds: 200)),
            ),
          ),
        ),
      );

      expect(find.textContaining("Try again in 4 minutes."), findsOneWidget);
    });

    testWidgets("renders empty state correctly", (tester) async {
      var actionFired = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsyncStatePanel.empty(
              message: "No comics found in your collection.",
              actionLabel: "Discover",
              onAction: () => actionFired = true,
            ),
          ),
        ),
      );

      expect(find.text("No comics found in your collection."), findsOneWidget);
      expect(find.text("Discover"), findsOneWidget);
      await tester.tap(find.text("Discover"));
      expect(actionFired, isTrue);
    });
  });
}
