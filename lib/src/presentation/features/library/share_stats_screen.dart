import "dart:io";
import "dart:ui" as ui;

import "package:auto_route/auto_route.dart";
import "package:flutter/rendering.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:gal/gal.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";
import "package:share_plus/share_plus.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/features/library/providers/collection_stats_provider.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/providers/period_stats_provider.dart";
import "package:takion/src/presentation/features/library/widgets/period_stats_sections.dart";
import "package:takion/src/presentation/features/library/widgets/stats_share_cards.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Turns chosen stats into pictures to share or save.
@RoutePage()
class ShareStatsScreen extends ConsumerStatefulWidget {
  const ShareStatsScreen({super.key, this.filter = LibraryFilter.month});

  final LibraryFilter filter;

  @override
  ConsumerState<ShareStatsScreen> createState() => _ShareStatsScreenState();
}

class _ShareStatsScreenState extends ConsumerState<ShareStatsScreen> {
  late LibraryFilter _filter = widget.filter;
  final _picked = {"summary"};
  final _pictures = <String, GlobalKey>{};
  bool _isBusy = false;

  /// Stays until the next period has loaded.
  List<StatsShareCard>? _cards;

  /// The chosen pictures as files, in the order they are shown.
  Future<List<File>> _render(List<StatsShareCard> cards) async {
    final folder = await getTemporaryDirectory();
    final files = <File>[];
    for (final card in cards) {
      final boundary = _pictures[card.id]?.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) continue;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) continue;
      final file = File("${folder.path}/takion_${card.id}.png");
      await file.writeAsBytes(bytes.buffer.asUint8List());
      files.add(file);
    }
    return files;
  }

  Future<void> _run(
    List<StatsShareCard> cards,
    Future<void> Function(List<File> files) action, {
    required String failure,
  }) async {
    setState(() => _isBusy = true);
    try {
      await action(await _render(cards));
    } catch (error) {
      AppLogger.error(failure, error: error);
      if (mounted) {
        TakionAlerts.safeError(context, error, userMessage: failure);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _share(List<StatsShareCard> cards) => _run(
    cards,
    (files) => SharePlus.instance.share(
      ShareParams(files: [for (final file in files) XFile(file.path)]),
    ),
    failure: "Could not share your stats",
  );

  void _save(List<StatsShareCard> cards) => _run(cards, (files) async {
    if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
      if (mounted) {
        TakionAlerts.error(
          context,
          "Takion needs the storage permission to save pictures.",
        );
      }
      return;
    }
    for (final file in files) {
      await Gal.putImage(file.path, album: "Takion");
    }
    if (!mounted) return;
    TakionAlerts.success(
      context,
      files.length == 1 ? "Picture saved" : "${files.length} pictures saved",
    );
  }, failure: "Could not save the pictures");

  @override
  Widget build(BuildContext context) {
    final reading = ref.watch(readingPeriodStatsProvider(_filter));
    final collection = ref.watch(collectionPeriodStatsProvider(_filter));
    final totals = ref.watch(collectionStatsProvider).value;
    if ((reading.value, collection.value) case (
      final reading?,
      final collection?,
    )) {
      _cards = buildStatsShareCards(
        filter: _filter,
        reading: reading,
        collection: collection,
        totals: totals,
        now: DateTime.now(),
      );
    }
    final cards = _cards;
    final picked = [
      for (final card in cards ?? const <StatsShareCard>[])
        if (_picked.contains(card.id)) card,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text("Share stats")),
      extendBody: true,
      bottomNavigationBar: cards == null || cards.isEmpty
          ? null
          : SelectionToolbar(
              isEnabled: picked.isNotEmpty,
              isBusy: _isBusy,
              actions: [
                (
                  icon: Icons.download_rounded,
                  label: "Save",
                  onTap: () => _save(picked),
                ),
                (
                  icon: Icons.share_outlined,
                  label: picked.length < 2 ? "Share" : "Share ${picked.length}",
                  onTap: () => _share(picked),
                ),
              ],
            ),
      body: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const VGap(8),
            PeriodSelector(
              selected: _filter,
              onSelected: (filter) => setState(() => _filter = filter),
            ),
            Expanded(
              child: cards == null
                  ? reading.hasError || collection.hasError
                        ? const EmptyContentState(
                            icon: Icons.error_outline,
                            message: "Could not load your stats.",
                          )
                        : const Center(child: StarLoader())
                  : cards.isEmpty
                  ? const EmptyContentState(
                      icon: Icons.bar_chart_rounded,
                      message: "Nothing to share for this period yet.",
                    )
                  : _buildPreviews(cards),
            ),
            SizedBox(height: FloatingDock.bottomSpace(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviews(List<StatsShareCard> cards) {
    // Not a lazy list: pictures are taken of previews that are off screen too.
    return SingleChildScrollView(
      key: ValueKey(_filter),
      scrollDirection: Axis.horizontal,
      padding: context.spaced(
        const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      child: Row(
        spacing: AppSpacing.of(context).size(12),
        children: [
          for (final card in cards)
            _Preview(
              key: ValueKey(card.id),
              card: card,
              pictureKey: _pictures.putIfAbsent(card.id, GlobalKey.new),
              isPicked: _picked.contains(card.id),
              onTap: () => setState(() {
                if (!_picked.remove(card.id)) _picked.add(card.id);
              }),
            ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    super.key,
    required this.card,
    required this.pictureKey,
    required this.isPicked,
    required this.onTap,
  });

  final StatsShareCard card;
  final GlobalKey pictureKey;
  final bool isPicked;
  final VoidCallback onTap;

  static const double _ring = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: isPicked,
      label: card.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          spacing: 10,
          children: [
            Expanded(
              child: Container(
                // The gap keeps the ring apart from pictures of its color.
                padding: const EdgeInsets.all(_ring),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    AppRadius.group + _ring * 2,
                  ),
                  border: Border.all(
                    color: isPicked ? colors.primary : Colors.transparent,
                    width: _ring,
                  ),
                ),
                child: AspectRatio(
                  aspectRatio: StatsShareCard.size.aspectRatio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.group),
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: pictureKey,
                        child: SizedBox.fromSize(
                          size: StatsShareCard.size,
                          child: card.child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(
                  isPicked ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 24,
                  color: isPicked ? colors.primary : colors.outline,
                ),
                Text(card.label, style: theme.textTheme.titleMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
