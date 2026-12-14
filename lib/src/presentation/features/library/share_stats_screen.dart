import "dart:io";
import "dart:math" as math;
import "dart:ui" as ui;

import "package:auto_route/auto_route.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:gal/gal.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";
import "package:share_plus/share_plus.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/theme/app_motion.dart";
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

  Widget _buildPreviews(List<StatsShareCard> cards) => _Steps(
    key: ValueKey(_filter),
    cards: cards,
    picked: _picked,
    pictureKeyOf: (card) => _pictures.putIfAbsent(card.id, GlobalKey.new),
    onToggle: (card) => setState(() {
      if (!_picked.remove(card.id)) _picked.add(card.id);
    }),
  );
}

/// The pictures one at a time, with the edges of the ones beside it.
class _Steps extends StatefulWidget {
  const _Steps({
    super.key,
    required this.cards,
    required this.picked,
    required this.pictureKeyOf,
    required this.onToggle,
  });

  final List<StatsShareCard> cards;
  final Set<String> picked;
  final GlobalKey Function(StatsShareCard card) pictureKeyOf;
  final void Function(StatsShareCard card) onToggle;

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> {
  final _controller = ScrollController();

  /// The card in the middle, with how far it is on its way to the next.
  final _position = ValueNotifier<double>(0);
  int _current = 0;
  double _step = 1;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      _position.value = _controller.offset / _step;
      final current = _position.value.round().clamp(0, widget.cards.length - 1);
      if (current == _current) return;
      HapticFeedback.selectionClick();
      setState(() => _current = current);
    });
  }

  @override
  void didUpdateWidget(_Steps oldWidget) {
    super.didUpdateWidget(oldWidget);
    _current = _current.clamp(0, widget.cards.length - 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    _position.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    final duration = AppMotion.of(context, AppMotion.standardDuration);
    if (duration == Duration.zero) {
      _controller.jumpTo(index * _step);
    } else {
      _controller.animateTo(
        index * _step,
        duration: duration,
        curve: AppMotion.standard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cards = widget.cards;
    final current = cards[_current.clamp(0, cards.length - 1)];
    final isPicked = widget.picked.contains(current.id);

    return Column(
      children: [
        const VGap(16),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gap = AppSpacing.of(context).size(12);
              // Narrow enough to see that there is more on both sides.
              final width = math.min(
                constraints.maxWidth * 0.8,
                (constraints.maxHeight - _Preview.frame * 2) *
                        StatsShareCard.size.aspectRatio +
                    _Preview.frame * 2,
              );
              _step = width + gap;
              // Not a lazy list: pictures are taken of previews that are off
              // screen too.
              return SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                physics: _StepPhysics(step: _step),
                padding: EdgeInsets.symmetric(
                  horizontal: (constraints.maxWidth - width) / 2,
                ),
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: Row(
                    spacing: gap,
                    children: [
                      for (final (index, card) in cards.indexed)
                        SizedBox(
                          width: width,
                          child: ValueListenableBuilder(
                            valueListenable: _position,
                            builder: (context, position, child) {
                              final away = (position - index).abs().clamp(0, 1);
                              return Transform.scale(
                                scale: 1 - 0.08 * away,
                                child: child,
                              );
                            },
                            child: _Preview(
                              key: ValueKey(card.id),
                              card: card,
                              pictureKey: widget.pictureKeyOf(card),
                              isPicked: widget.picked.contains(card.id),
                              // A card at the side comes to the middle first.
                              onTap: () => index == _current
                                  ? widget.onToggle(card)
                                  : _goTo(index),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const VGap(8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: "Previous",
              onPressed: _current > 0 ? () => _goTo(_current - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Flexible(
              child: TextButton.icon(
                onPressed: () => widget.onToggle(current),
                icon: Icon(
                  isPicked ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: isPicked ? colors.primary : colors.outline,
                ),
                label: Text(
                  current.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: "Next",
              onPressed: _current < cards.length - 1
                  ? () => _goTo(_current + 1)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              for (final (index, card) in cards.indexed)
                AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.fadeDuration),
                  width: index == _current ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    // Filled for the ones that are chosen.
                    color: widget.picked.contains(card.id)
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
        const VGap(12),
      ],
    );
  }
}

/// Comes to rest with a card in the middle, and goes one card at a time.
class _StepPhysics extends ScrollPhysics {
  const _StepPhysics({required this.step, super.parent});

  final double step;

  @override
  _StepPhysics applyTo(ScrollPhysics? ancestor) =>
      _StepPhysics(step: step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final page = position.pixels / step;
    final target = switch (velocity) {
      _ when velocity > tolerance.velocity => page.ceilToDouble(),
      _ when velocity < -tolerance.velocity => page.floorToDouble(),
      _ => page.roundToDouble(),
    };
    final end = (target * step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((end - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      end,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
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

  /// The ring and the gap that keeps it apart from pictures of its color.
  static const double frame = _ring * 2;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isPicked,
      label: card.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(_ring),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.group + frame),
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
      ),
    );
  }
}
