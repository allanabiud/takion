import "package:cached_network_image/cached_network_image.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";

/// Makes the cover in a row or card travel to the page it opens, and back.
///
/// Only the cover tapped last on a page is tagged. The same comic can be shown
/// twice on one page, and two heroes with the same tag would be an error.
class CoverHero extends StatefulWidget {
  const CoverHero({
    super.key,
    required this.tag,
    required this.imageUrl,
    required this.onTap,
    required this.builder,
    this.fit = BoxFit.cover,
    this.circular = false,
  });

  /// The tag on the page that opens. No tag means no transition.
  final String? tag;
  final String? imageUrl;
  final VoidCallback? onTap;
  final BoxFit fit;
  final bool circular;

  /// Builds the row. Wrap the cover with `hero`, and give `onTap` to the part
  /// that is tapped.
  final Widget Function(
    BuildContext context,
    Widget Function(Widget cover) hero,
    VoidCallback? onTap,
  )
  builder;

  @override
  State<CoverHero> createState() => _CoverHeroState();
}

class _CoverHeroState extends State<CoverHero> {
  static final _tappedLast = Expando<_CoverHeroState>();

  bool _isTapped = false;

  bool get _hasCover =>
      widget.tag != null && (widget.imageUrl?.trim().isNotEmpty ?? false);

  void _handleTap() {
    final route = ModalRoute.of(context);
    if (route != null &&
        _hasCover &&
        !MediaQuery.disableAnimationsOf(context)) {
      final previous = _tappedLast[route];
      if (previous != null && previous != this && previous.mounted) {
        previous.setState(() => previous._isTapped = false);
      }
      _tappedLast[route] = this;
      setState(() => _isTapped = true);
    }
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _buildHero,
    widget.onTap == null ? null : _handleTap,
  );

  Widget _buildHero(Widget cover) {
    if (!_hasCover) return cover;
    final hero = Hero(
      tag: widget.tag!,
      transitionOnUserGestures: true,
      // Both ways, show this small cover until the large one has loaded.
      flightShuttleBuilder: (_, _, _, _, _) {
        final covers = Stack(
          fit: StackFit.expand,
          children: [
            cover,
            CachedNetworkImage(
              imageUrl: widget.imageUrl!,
              fit: widget.fit,
              memCacheWidth: 720,
              fadeInDuration: const Duration(milliseconds: 100),
              placeholder: (_, _) => const SizedBox.shrink(),
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          ],
        );
        return widget.circular
            ? ClipOval(child: covers)
            : ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.cover),
                child: covers,
              );
      },
      child: cover,
    );
    // Always in the tree, so tapping does not rebuild the cover and make its
    // picture load again just as it starts to move.
    return HeroMode(enabled: _isTapped, child: hero);
  }
}
