import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

void main() {
  testWidgets("the page bar floats over the end of the page", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          extendBody: true,
          body: CustomScrollView(
            slivers: [
              SliverList.builder(
                itemCount: 40,
                itemBuilder: (_, i) => SizedBox(height: 50, child: Text("$i")),
              ),
              const SliverDockSpace(),
            ],
          ),
          bottomNavigationBar: PageBar(
            currentPage: 3,
            totalPages: 14,
            isLoading: false,
            onPrevious: () {},
            onNext: () {},
          ),
        ),
      ),
    );
    final bar = tester.getRect(find.byType(PageBar));
    expect(bar.height, lessThan(110));
    expect(find.text("3 / 14", findRichText: true), findsOneWidget);

    // The last row can be scrolled clear of it.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text("39")).bottom,
      lessThanOrEqualTo(bar.top + 16),
    );
  });

  testWidgets("a choice in rows reports the tapped one", (tester) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChoiceRows<String>(
            choices: const [
              (value: "a", label: "First", icon: null),
              (value: "b", label: "Second", icon: null),
            ],
            selected: const {"a"},
            onSelected: (value) => chosen = value,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text("Second"));
    expect(chosen, "b");
  });
}
