import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/detail_header.dart";

/// Goes around a details page to notice when its sheet is pulled over the
/// cover. Covers fly above everything, so going back from there would bring a
/// hidden cover out in front of the sheet.
class SheetCoverScope extends StatefulWidget {
  const SheetCoverScope({super.key, required this.child});

  final Widget child;

  @override
  State<SheetCoverScope> createState() => _SheetCoverScopeState();
}

class _SheetCoverScopeState extends State<SheetCoverScope> {
  final _isCovered = ValueNotifier(false);

  @override
  void dispose() {
    _isCovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<DraggableScrollableNotification>(
        onNotification: (notification) {
          _isCovered.value = notification.extent > DetailLayout.sheetSize + .03;
          return false;
        },
        child: _SheetCover(notifier: _isCovered, child: widget.child),
      );
}

class _SheetCover extends InheritedNotifier<ValueNotifier<bool>> {
  const _SheetCover({required super.notifier, required super.child});
}

/// Holds the cover of a page in a [SheetCoverScope]. It only flies while the
/// sheet leaves it in view.
class SheetCoverHero extends StatelessWidget {
  const SheetCoverHero({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SheetCover>();
    return HeroMode(enabled: !(scope?.notifier?.value ?? false), child: child);
  }
}
