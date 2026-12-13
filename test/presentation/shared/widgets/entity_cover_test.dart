import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/entity_cover.dart";

void main() {
  group("EntityCover", () {
    testWidgets("renders favorite icon when isFavorite is true", (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EntityCover(
              imageUrl: null,
              placeholderLabel: "SM",
              isFavorite: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets("keeps the cover clear while a change waits to be sent", (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EntityCover(
              imageUrl: null,
              placeholderLabel: "SM",
              syncStatus: "pending",
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);
      expect(find.byIcon(Icons.sync_problem_outlined), findsNothing);
    });

    testWidgets("renders sync_problem icon when syncStatus is failed", (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EntityCover(
              imageUrl: null,
              placeholderLabel: "SM",
              syncStatus: "failed",
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.sync_problem_outlined), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);
    });

    testWidgets(
      "renders both role badge and syncStatus when both are present",
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: EntityCover(
                imageUrl: null,
                placeholderLabel: "SM",
                role: ItemRole.prologue,
                syncStatus: "failed",
              ),
            ),
          ),
        );

        expect(find.text("Prologue"), findsOneWidget);
        expect(find.byIcon(Icons.sync_problem_outlined), findsOneWidget);
      },
    );
  });
}
