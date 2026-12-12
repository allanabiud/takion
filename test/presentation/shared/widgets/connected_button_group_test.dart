import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/connected_button_group.dart";

void main() {
  testWidgets("fits a narrow screen with large text and reports the choice", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 600);
    addTearDown(tester.view.reset);
    var chosen = "week";

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ConnectedButtonGroup(
              buttons: const [
                ConnectedButton(value: "week", label: "Week"),
                ConnectedButton(value: "month", label: "Month"),
                ConnectedButton(value: "year", label: "Year"),
                ConnectedButton(value: "all", label: "All time"),
              ],
              selected: chosen,
              onSelected: (value) => setState(() => chosen = value),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("All time"));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(chosen, "all");
  });
}
