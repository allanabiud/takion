import "package:material_ui/material_ui.dart";

/// The name under a cover. It takes the height of two lines also when it needs
/// one, so whatever is below lines up with the cards beside it.
class TwoLineTitle extends StatelessWidget {
  const TwoLineTitle(this.text, {super.key, this.fontSize = 13});

  final String text;
  final double fontSize;

  static const double _lineHeight = 1.25;

  @override
  Widget build(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(fontSize) * _lineHeight;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: line * 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: fontSize,
          height: _lineHeight,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
