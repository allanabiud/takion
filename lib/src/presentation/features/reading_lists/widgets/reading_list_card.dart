import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/reading_lists/providers/metron_reading_lists_provider.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_cover.dart";
import "package:takion/src/presentation/features/reading_lists/widgets/reading_list_wall.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A reading list as a row of a grouped list, with a corner of its covers
/// behind it.
class ReadingListCard extends ConsumerWidget {
  final LocalReadingList list;
  final VoidCallback onTap;
  final bool isSelected;

  /// Whether the list is in the library, or the comic is in the list.
  final bool alreadyExists;
  final double? averageRating;
  final int? ratingCount;
  final bool isMetronBrowse;
  final bool isFirst;
  final bool isLast;
  final double horizontalMargin;

  const ReadingListCard({
    super.key,
    required this.list,
    required this.onTap,
    this.isSelected = false,
    this.alreadyExists = false,
    this.averageRating,
    this.ratingCount,
    this.isMetronBrowse = false,
    this.isFirst = true,
    this.isLast = true,
    this.horizontalMargin = 16,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sourceId = this.list.metronSourceId;
    // Metron's lists do not say what is in them.
    final list = isMetronBrowse && this.list.items.isEmpty && sourceId != null
        ? this.list.copyWith(
            items:
                ref.watch(metronListPreviewProvider(sourceId)).value ??
                const [],
          )
        : this.list;
    final colors = theme.colorScheme;
    final spacing = AppSpacing.of(context);
    final status = ref.watch(readingListProgressProvider(list));
    final isFavorite =
        ref.watch(isReadingListFavoriteProvider(list.id)).value ?? false;

    final source = list.metronAttributionSource?.trim() ?? "";
    final type = list.metronListType?.trim() ?? "";
    final rating = averageRating ?? 0;
    final isPreview = isMetronBrowse && !alreadyExists;
    final isPicker = alreadyExists && !isMetronBrowse;

    final first = list.items.firstOrNull;
    final start = [
      first?.seriesName,
      if (first?.issueNumber case final number?) "#$number",
    ].nonNulls.join(" ");

    final ink = isSelected ? colors.onPrimaryContainer : null;
    final meta = theme.textTheme.bodyMedium?.copyWith(
      color: ink ?? colors.onSurfaceVariant,
    );

    return GroupedSurface(
      isFirst: isFirst,
      isLast: isLast,
      horizontalMargin: horizontalMargin,
      selected: isSelected,
      onTap: onTap,
      child: Opacity(
        opacity: isPicker ? 0.6 : 1,
        child: ConstrainedBox(
          // So lists line up whatever covers they have.
          constraints: BoxConstraints(
            minHeight:
                ReadingListCover.sizeFor(spacing.cover(54)).height +
                spacing.size(20),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                end: -40,
                top: -spacing.cover(70),
                width: spacing.cover(320),
                height: spacing.cover(270),
                child: _Wall(
                  covers: readingListWallCovers(
                    ref,
                    list,
                    fetches: !isMetronBrowse,
                  ),
                  color: isSelected
                      ? colors.primaryContainer
                      : colors.surfaceContainer,
                  tileWidth: spacing.cover(50),
                ),
              ),
              SpacedPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          Text(
                            list.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (isPreview && start.isNotEmpty)
                            Text(
                              "Starts with $start",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: meta,
                            ),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (!isPreview && status.totalCount == 0)
                                Text("Empty", style: meta),
                              if (isPreview && type.isNotEmpty)
                                Text(_sentenceCase(type), style: meta),
                              if (source.isNotEmpty) Text(source, style: meta),
                              if (isPreview && rating > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 4,
                                  children: [
                                    Icon(
                                      Icons.star,
                                      size: 16,
                                      color: colors.primary,
                                    ),
                                    Text(
                                      "${rating.toStringAsFixed(1)}"
                                      "${(ratingCount ?? 0) > 0 ? " ($ratingCount)" : ""}",
                                      style: meta,
                                    ),
                                  ],
                                ),
                              if (alreadyExists) const _Tag("Added"),
                              if (list.syncStatus == "failed" ||
                                  list.syncStatus == "conflict")
                                Icon(
                                  Icons.sync_problem,
                                  size: 18,
                                  color: colors.error,
                                  semanticLabel: "Not synced",
                                ),
                              if (isFavorite)
                                Icon(
                                  Icons.favorite,
                                  size: 18,
                                  color: ink ?? colors.primary,
                                  semanticLabel: "Favorite",
                                ),
                            ],
                          ),
                          if (!isPreview && status.totalCount > 0)
                            SpinesWithCount(
                              total: status.totalCount,
                              read: status.readCount,
                            ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (isSelected || isPicker) ...[
                      const HGap(12),
                      Icon(
                        Icons.check_circle,
                        color: isSelected
                            ? colors.onPrimaryContainer
                            : colors.outline,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A corner of the list's [ReadingListWall] at the end of the card, fading
/// into it towards the text.
class _Wall extends StatelessWidget {
  const _Wall({
    required this.covers,
    required this.color,
    required this.tileWidth,
  });

  final List<String> covers;
  final Color color;
  final double tileWidth;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ReadingListWall(covers: covers, tileWidth: tileWidth, degrees: -14),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            stops: const [0.18, 0.6],
            colors: [color, color.withValues(alpha: 0.15)],
          ),
        ),
      ),
    ],
  );
}

/// Metron sends some list types in capitals.
String _sentenceCase(String text) =>
    text[0].toUpperCase() + text.substring(1).toLowerCase();

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: context.spaced(
        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.inner),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
