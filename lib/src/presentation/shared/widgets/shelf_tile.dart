import "dart:math" as math;

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";
import "package:takion/src/presentation/shared/widgets/cover_lean.dart";
import "package:takion/src/presentation/shared/widgets/skeleton.dart";
import "package:takion/src/core/theme/app_spacing.dart";

/// A place to go, with what is in it.
class ShelfEntry {
  const ShelfEntry({
    required this.icon,
    required this.label,
    required this.covers,
    required this.onTap,
    this.count,
    this.hasFailed = false,
  });

  final IconData icon;
  final String label;

  /// Null until it is known, when a gap of its size stands in for it.
  final int? count;

  /// Null until they are known, and empty when there is nothing to show.
  final List<String>? covers;
  final VoidCallback onTap;

  /// What is in it could not be loaded: a dash for its number, no covers.
  final bool hasFailed;

  bool get isPlain => hasFailed || (covers?.isEmpty ?? false);
}

/// A [ShelfEntry] as a tile: its name, how many comics there are, and a few of
/// their covers leaning in beside them ([CoverLean]). Without covers it is
/// only as high as its name.
class ShelfTile extends StatelessWidget {
  const ShelfTile({
    super.key,
    required this.entry,
    this.isWide = false,
    this.corners,
  });

  final ShelfEntry entry;

  /// Whether it has a row to itself, with the covers beside the name.
  final bool isWide;
  final BorderRadius? corners;

  /// The rows for a [TileGroup]: entries with covers first, two to a row, then
  /// those without.
  static List<List<Widget Function(BorderRadius corners)>> arrange(
    BuildContext context,
    List<ShelfEntry> entries,
  ) {
    final columns = TileGroup.isLargeText(context) ? 1 : 2;
    return [
      for (final isPlain in [false, true])
        for (final row in _split([
          for (final entry in entries)
            if (entry.isPlain == isPlain) entry,
        ], columns))
          [
            for (final entry in row)
              (corners) => ShelfTile(
                key: ValueKey(entry.label),
                entry: entry,
                isWide: row.length == 1,
                corners: corners,
              ),
          ],
    ];
  }

  static List<List<ShelfEntry>> _split(List<ShelfEntry> entries, int size) => [
    for (var i = 0; i < entries.length; i += size)
      entries.sublist(i, math.min(i + size, entries.length)),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count = entry.count;
    final spacing = AppSpacing.of(context);
    final isPlain = entry.isPlain;
    final content = isPlain
        ? SpacedPadding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 16 : 12,
              vertical: 12,
            ),
            child: _buildName(context, count: count, showsCount: true),
          )
        : ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: isWide
                  ? spacing.cover(84) + spacing.size(36)
                  : spacing.cover(81) + spacing.size(34) + 36,
            ),
            child: isWide ? _buildWide(context) : _buildNarrow(context),
          );
    return Semantics(
      button: true,
      label: count == null ? entry.label : "${entry.label}, $count",
      excludeSemantics: true,
      onTap: entry.onTap,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: corners ?? BorderRadius.circular(AppRadius.group),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (!isPlain)
              Positioned.fill(
                child: _buildCovers(
                  context,
                  places: isWide ? 4 : 3,
                  cardWidth: isWide ? 80 : 62,
                ),
              ),
            content,
            // Above the covers, so a tap shows on them too.
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    entry.onTap();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The number and name on the side away from the covers.
  Widget _buildWide(BuildContext context) => SpacedPadding(
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    child: Row(
      children: [
        // Text keeps to the half the covers do not show in.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_buildCount(context, entry.count), _buildName(context)],
          ),
        ),
        const Spacer(),
      ],
    ),
  );

  /// The name at the top and the number below it, with the covers in the
  /// corner they leave.
  Widget _buildNarrow(BuildContext context) => SpacedPadding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildName(context),
        // Clear of the covers, in the half they do not show in.
        FractionallySizedBox(
          widthFactor: 0.5,
          alignment: AlignmentDirectional.centerStart,
          child: _buildCount(context, entry.count),
        ),
      ],
    ),
  );

  Widget _buildCount(BuildContext context, int? count) {
    final style = Theme.of(
      context,
    ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700);
    if (entry.hasFailed) return Text("–", style: style);
    return FillIn(
      isLoading: count == null,
      placeholder: SkeletonLine(width: 48, style: style),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: AnimatedCounterText(value: count ?? 0, style: style),
      ),
    );
  }

  Widget _buildName(
    BuildContext context, {
    int? count,
    bool showsCount = false,
  }) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        spacing: 8,
        children: [
          Icon(entry.icon, size: 22, color: theme.colorScheme.primary),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                entry.label,
                maxLines: 1,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (showsCount && entry.hasFailed)
            Text(
              "–",
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            )
          else if (showsCount)
            FillIn(
              isLoading: count == null,
              alignment: AlignmentDirectional.centerEnd,
              placeholder: SkeletonLine(
                width: 24,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: AnimatedCounterText(
                value: count ?? 0,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCovers(
    BuildContext context, {
    required int places,
    required double cardWidth,
  }) {
    final covers = entry.covers;
    final shown = covers?.take(places).toList() ?? const <String>[];
    final cards = covers == null
        ? places
        : math.max(shown.length, math.min(entry.count ?? 0, places));
    return CoverLean.urls(
      // It opens once the covers are there.
      key: ValueKey(covers == null),
      // Comics whose covers are not stored have a blank card.
      urls: [...shown, for (var i = shown.length; i < cards; i++) null],
      cardWidth: AppSpacing.of(context).cover(cardWidth),
      shape: isWide ? CoverLeanShape.row : CoverLeanShape.corner,
      color: Theme.of(context).colorScheme.surfaceContainer,
      opens: covers != null,
    );
  }
}

/// A place to go without covers to show, in the same group as [ShelfTile]s.
class PageLinkTile extends StatelessWidget {
  const PageLinkTile({
    super.key,
    required this.icon,
    required this.label,
    required this.corners,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String label;
  final String? value;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: corners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            spacing: 8,
            children: [
              Icon(icon, size: 22, color: colors.primary),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (value case final value?)
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts tiles in a connected group, with large corners only on the outside.
/// Each inner list is one row. Large text gives every tile its own row.
class TileGroup extends StatelessWidget {
  const TileGroup({super.key, required this.rows});

  final List<List<Widget Function(BorderRadius corners)>> rows;

  static bool isLargeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(14) / 14 > 1.4;

  @override
  Widget build(BuildContext context) {
    final rows = isLargeText(context)
        ? [
            for (final row in this.rows)
              for (final tile in row) [tile],
          ]
        : this.rows;
    Radius radius({required bool isOuter}) =>
        Radius.circular(isOuter ? AppRadius.group : AppRadius.inner);

    return SpacedPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        spacing: 3,
        children: [
          for (final (y, row) in rows.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  for (final (x, tile) in row.indexed)
                    Expanded(
                      child: tile(
                        BorderRadius.only(
                          topLeft: radius(isOuter: y == 0 && x == 0),
                          topRight: radius(
                            isOuter: y == 0 && x == row.length - 1,
                          ),
                          bottomLeft: radius(
                            isOuter: y == rows.length - 1 && x == 0,
                          ),
                          bottomRight: radius(
                            isOuter:
                                y == rows.length - 1 && x == row.length - 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
