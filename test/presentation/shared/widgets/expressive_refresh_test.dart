import "dart:async";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  testWidgets("a pull shows the star and refreshes", (tester) async {
    final done = Completer<void>();
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExpressiveRefreshIndicator(
            onRefresh: () {
              refreshes++;
              return done.future;
            },
            child: ListView(
              children: [for (var i = 0; i < 30; i++) Text("Row $i")],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(StarLoader), findsNothing);

    await tester.fling(find.text("Row 0"), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(refreshes, 1);
    expect(find.byType(StarLoader), findsOneWidget);

    done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StarLoader), findsNothing);
  });
}
