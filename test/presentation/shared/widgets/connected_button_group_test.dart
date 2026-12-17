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

  testWidgets("a swipe rebuilds the tabs only when the chosen one changes", (
    tester,
  ) async {
    late TabController tabs;
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultTabController(
          length: 2,
          child: Builder(
            builder: (context) {
              tabs = DefaultTabController.of(context);
              return const Scaffold(
                appBar: ConnectedTabBar(labels: ["Issues", "Series"]),
              );
            },
          ),
        ),
      ),
    );
    ConnectedButtonGroup<int> group() =>
        tester.widget(find.byType(ConnectedButtonGroup<int>));
    final before = group();

    // Part of the way, as a finger drags the pages.
    tabs.offset = 0.3;
    await tester.pump();
    expect(identical(group(), before), isTrue);

    tabs.offset = 0.7;
    await tester.pump();
    expect(group().selected, 1);
  });

  testWidgets("a button springs to its shape and settles there", (
    tester,
  ) async {
    var selected = 0;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return ConnectedButtonGroup<int>(
                buttons: const [
                  ConnectedButton(value: 0, label: "Week"),
                  ConnectedButton(value: 1, label: "All"),
                ],
                selected: selected,
                onSelected: (_) {},
              );
            },
          ),
        ),
      ),
    );
    RRect clip(String label) {
      final clipRRect = tester.widget<ClipRRect>(
        find.ancestor(of: find.text(label), matching: find.byType(ClipRRect)),
      );
      return clipRRect.clipper!.getClip(const Size(100, 48));
    }

    final chosen = clip("Week").tlRadiusX;
    final other = clip("All").tlRadiusX;
    expect(chosen, isNot(other));

    update(() => selected = 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = clip("All").tlRadiusX;
    expect(halfway, isNot(other));
    await tester.pumpAndSettle();
    expect(clip("All").tlRadiusX, chosen);
    expect(clip("Week").tlRadiusX, isNot(chosen));
  });
}
