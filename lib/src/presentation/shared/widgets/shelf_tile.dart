import "dart:math" as math;

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/animated_counter_text.dart";
import "package:takion/src/presentation/shared/widgets/cover_fan.dart";
import "package:takion/src/core/theme/app_spacing.dart";

/// A place to go, with what is in it.
class ShelfEntry {
  const ShelfEntry({
    required this.icon,
    required this.label,
    required this.covers,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;

  /// Not shown until it is known.
  final int? count;

  /// Null until they are known, and empty when there is nothing to show.
  final List<String>? covers;
  final VoidCallback onTap;

  bool get isPlain => covers?.isEmpty ?? false;
}

/// A [ShelfEntry] as a tile: its name, how many comics there are, and a few of
/// their covers. Without covers it is only as high as its name.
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
    return Semantics(
      button: true,
      label: count == null ? entry.label : "${entry.label}, $count",
      excludeSemantics: true,
      onTap: entry.onTap,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: corners ?? BorderRadius.circular(AppRadius.group),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            entry.onTap();
          },
          child: entry.isPlain
              ? SpacedPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 16 : 12,
                    vertical: 12,
                  ),
                  child: _buildName(context, count: count),
                )
              : isWide
              ? _buildWide(context)
              : SpacedPadding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: AppSpacing.of(context).size(10),
                    children: [
                      _buildName(context, count: count),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _buildFan(context, places: 3, cardWidth: 54),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildWide(BuildContext context) => SpacedPadding(
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (entry.count case final count?)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedCounterText(
                    value: count,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              _buildName(context),
            ],
          ),
        ),
        _buildFan(context, places: 5, cardWidth: 54),
      ],
    ),
  );

  Widget _buildName(BuildContext context, {int? count}) {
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
          if (count != null)
            AnimatedCounterText(
              value: count,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFan(
    BuildContext context, {
    required int places,
    required double cardWidth,
  }) {
    final covers = entry.covers;
    final shown = covers?.take(places).toList() ?? const <String>[];
    final cards = covers == null
        ? places
        : math.max(shown.length, math.min(entry.count ?? 0, places));
    return CoverFan.urls(
      // It opens once the covers are there.
      key: ValueKey(covers == null),
      // Comics whose covers are not stored have a blank card.
      urls: [...shown, for (var i = shown.length; i < cards; i++) null],
      cardWidth: AppSpacing.of(context).cover(cardWidth),
      degrees: places > 3 ? 6 : 9,
      step: places > 3 ? 0.46 : 0.55,
      edgeColor: Theme.of(context).colorScheme.surfaceContainer,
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
