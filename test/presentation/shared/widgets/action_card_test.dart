import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/action_card.dart";

void main() {
  testWidgets("can be placed in an Expanded", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            Expanded(
              child: ActionCard(icon: Icons.star, value: "3", label: "Read"),
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
