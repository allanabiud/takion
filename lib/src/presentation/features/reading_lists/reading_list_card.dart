import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/reading_list_cover.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A reading list as a row of a grouped list.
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
    final colors = theme.colorScheme;
    final status =
        ref.watch(readingListEffectiveStatusProvider(list)).value ??
        (readCount: 0, totalCount: list.items.length, progress: 0.0);
    final isFavorite =
        ref.watch(isReadingListFavoriteProvider(list.id)).value ?? false;

    final source = list.metronAttributionSource?.trim() ?? "";
    final type = list.metronListType?.trim() ?? "";
    final rating = averageRating ?? 0;
    final isPreview = isMetronBrowse && !alreadyExists;
    final isPicker = alreadyExists && !isMetronBrowse;

    final unit = list.contentType == ListContentType.series
        ? "series"
        : status.totalCount == 1
        ? "issue"
        : "issues";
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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ReadingListCover(
                list: list,
                peekOffset: 6,
                allowRemoteCoverFetch: false,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      list.title,
                      style: theme.textTheme.titleMedium?.copyWith(color: ink),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (!isPreview)
                          Text(
                            status.totalCount == 0
                                ? "Empty"
                                : status.progress >= 1
                                ? "All ${status.totalCount} $unit read"
                                : "${status.readCount} of "
                                      "${status.totalCount} $unit read",
                            style: meta,
                          ),
                        if (isPreview && type.isNotEmpty)
                          Text(_sentenceCase(type), style: meta),
                        if (source.isNotEmpty) Text(source, style: meta),
                        if (isPreview && rating > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Icon(Icons.star, size: 16, color: colors.primary),
                              Text(
                                "${rating.toStringAsFixed(1)}"
                                "${(ratingCount ?? 0) > 0 ? " ($ratingCount)" : ""}",
                                style: meta,
                              ),
                            ],
                          ),
                        if (alreadyExists) const _Tag("Added"),
                        if (isFavorite)
                          Icon(
                            Icons.favorite,
                            size: 18,
                            color: ink ?? colors.primary,
                            semanticLabel: "Favorite",
                          ),
                      ],
                    ),
                    if (!isPreview)
                      WavyProgress(
                        value: status.progress,
                        color: ink,
                        semanticsLabel: "Read",
                      ),
                  ],
                ),
              ),
              if (isSelected || isPicker) ...[
                const SizedBox(width: 12),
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
      ),
    );
  }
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
