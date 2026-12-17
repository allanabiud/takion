import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/widgets/issue_card.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_metadata_provider.dart";
import "package:takion/src/presentation/features/reading_lists/providers/reading_list_item_status_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_card.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class ReadingListGridItem extends ConsumerWidget {
  final LocalReadingListItem item;
  final VoidCallback onTap;
  final bool isSelected;

  /// Its place in a list in reading order, counted from 1.
  final int? position;

  const ReadingListGridItem({
    super.key,
    required this.item,
    required this.onTap,
    this.isSelected = false,
    this.position,
  });

  /// Three to a row, with room for names of two lines at any text size.
  static SliverGridDelegate gridDelegate(BuildContext context) {
    final spacing = CoverCard.gapOf(context);
    final width =
        (MediaQuery.sizeOf(context).width -
            2 * AppSpacing.of(context).size(16) -
            2 * spacing) /
        3;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      mainAxisExtent: CoverCard.heightFor(
        context,
        names: const ["1\n2"],
        width: width,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final stored = ref
        .watch(readingListItemMetadataProvider(item.metadataKey))
        .value;
    final isRead = ref.watch(readingListItemIsReadProvider(item));

    return Semantics(
      selected: isSelected,
      child: AnimatedScale(
        scale: isSelected ? 0.95 : 1,
        duration: AppMotion.of(context, AppMotion.fadeDuration),
        curve: AppMotion.standard,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCard(ref, stored, isRead: isRead),
            if (isSelected)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.primary, width: 3),
                    borderRadius: BorderRadius.circular(AppRadius.coverCard),
                  ),
                  // Clear of the role and favorite badges in the corners.
                  child: Align(
                    alignment: const Alignment(0, -0.4),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.primary,
                          shape: const CircleBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.check_rounded,
                            size: 22,
                            color: colors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The label with its place in front, or null to keep the usual one.
  String? _withPosition(String label) => switch (position) {
    null => null,
    final place when label.isEmpty => "$place",
    final place => "$place · $label",
  };

  Widget _buildCard(WidgetRef ref, Object? stored, {required bool isRead}) {
    final id = item.metronId;
    if (item.isSeries) {
      final details = stored is SeriesDetails ? stored : null;
      return SeriesCard(
        series: SeriesList(
          id: id,
          name: details?.name ?? (item.hasName ? item.seriesName! : "Series"),
          yearBegan: details?.yearBegan ?? item.yearBegan,
          volume: details?.volume ?? item.seriesVolume,
          issueCount: details?.issueCount,
          seriesType: details?.seriesType?.name,
        ),
        imageUrl: details?.image,
        onTap: onTap,
        width: double.infinity,
        isRead: isRead,
        role: item.role,
        label: _withPosition(
          (details?.yearBegan ?? item.yearBegan)?.toString() ?? "",
        ),
      );
    }

    final details = stored is IssueDetails ? stored : null;
    final storedName = details?.series?.name.trim() ?? "";
    final name = storedName.isNotEmpty
        ? storedName
        : item.hasName
        ? item.seriesName!
        : "Issue";
    final number = details?.number ?? item.issueNumber?.trim() ?? "";
    final status = ref.watch(issueCollectionStatusProvider(id));
    return IssueCard(
      issueId: id > 0 ? id : null,
      imageUrl: details?.image,
      title: number.isEmpty ? name : "$name #$number",
      seriesId: details?.series?.id ?? item.seriesId,
      seriesName: name,
      issueNumber: number,
      label: _withPosition(number.isEmpty ? "" : "#$number"),
      onTap: onTap,
      width: double.infinity,
      isRead: isRead,
      isCollected: status?.isCollected ?? false,
      isWishlisted: status?.isWishlisted ?? false,
      releaseDate:
          details?.storeDate ??
          details?.coverDate ??
          item.storeDate ??
          item.coverDate,
      role: item.role,
      compact: true,
    );
  }
}
