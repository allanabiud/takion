import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/series/providers/series_cover_provider.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/widgets/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueCard extends ConsumerWidget {
  final int? issueId;
  final String? imageUrl;
  final String title;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// [CoverCard.widthOf] if null.
  final double? width;
  final bool? isCollected;
  final bool? isWishlisted;
  final bool? isRead;
  final String? syncStatus;
  final ItemRole? role;
  final bool compact;
  final int? seriesId;

  /// Needed to tell an upcoming issue of a subscribed series from a back issue.
  final DateTime? releaseDate;
  final String? seriesName;
  final String? issueNumber;

  /// Whether it is picked, while choosing several. Null otherwise.
  final bool? selected;

  /// In place of the number, such as its place in a reading list.
  final String? label;

  const IssueCard({
    super.key,
    this.issueId,
    this.imageUrl,
    required this.title,
    this.onTap,
    this.onLongPress,
    this.width,
    this.isCollected,
    this.isWishlisted,
    this.isRead,
    this.releaseDate,
    this.syncStatus,
    this.role,
    this.compact = false,
    this.seriesId,
    this.seriesName,
    this.issueNumber,
    this.selected,
    this.label,
  });

  /// How tall a card this wide is under the longest of these titles.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> titles,
    double? width,
    bool compact = false,
  }) => CoverCard.heightFor(
    context,
    names: titles.map((title) => splitIssueTitle(title).name),
    width: width ?? CoverCard.widthOf(context),
    compact: compact,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:name, :number) = splitIssueTitle(title);
    final width = this.width ?? CoverCard.widthOf(context);
    final imageUrl = watchIssueCover(
      ref,
      known: this.imageUrl,
      issueId: issueId,
      seriesId: seriesId,
    );
    final isFavorite =
        issueId != null &&
        ref.watch(favoriteIssueIdsProvider).asData?.value.contains(issueId!) ==
            true;
    final id = issueId;
    final providerStatus = id == null
        ? null
        : ref.watch(issueCollectionStatusProvider(id));
    final isPulled =
        id != null &&
        ref.watch(
          issueIsPulledProvider((
            issueId: id,
            seriesId: seriesId,
            releaseDate: releaseDate,
          )),
        );

    final effectiveIsCollected =
        providerStatus?.isCollected ?? isCollected ?? false;
    final effectiveIsWishlisted =
        providerStatus?.isWishlisted ?? isWishlisted ?? false;
    final effectiveIsRead = providerStatus?.isRead ?? isRead ?? false;
    final effectiveSyncStatus = providerStatus?.syncStatus ?? syncStatus;

    final hasStatus =
        isPulled ||
        effectiveIsCollected ||
        effectiveIsRead ||
        effectiveIsWishlisted;

    final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;
    final cacheWidth = width.isInfinite
        ? null
        : (width * devicePixelRatio).round();

    final effectiveOnLongPress =
        onLongPress ??
        (issueId != null
            ? () {
                Feedback.forLongPress(context);
                showScrobbleSheet(
                  context: context,
                  ref: ref,
                  issueId: issueId!,
                  sheetTitle: name.isEmpty && seriesName != null
                      ? "$seriesName $title"
                      : title,
                  seriesId: seriesId,
                  seriesName: seriesName,
                  issueNumber: issueNumber,
                  imageUrl: imageUrl,
                );
              }
            : null);

    return RepaintBoundary(
      child: CoverHero(
        tag: id == null ? null : "issue-cover-$id",
        imageUrl: imageUrl,
        onTap: onTap,
        builder: (context, hero, onTap) => CoverCard(
          width: width,
          selected: selected ?? false,
          onTap: onTap,
          onLongPress: effectiveOnLongPress,
          cover: hero(
            EntityCover(
              imageUrl: imageUrl,
              placeholderLabel: coverLabel(title),
              corners: CoverCard.corners,
              isFavorite: isFavorite,
              isRead: effectiveIsRead,
              role: role,
              syncStatus: effectiveSyncStatus,
              cacheWidth: cacheWidth,
            ),
          ),
          caption: CoverCaption(
            compact: compact,
            label: label ?? number,
            name: name,
            status: selected != null
                ? Icon(
                    selected!
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: CoverCaption.statusSize(compact: compact),
                    color: selected!
                        ? Theme.of(context).colorScheme.onPrimaryContainer
                        : Theme.of(context).colorScheme.outline,
                  )
                : (label ?? number).isEmpty && !hasStatus
                ? null
                : StatusIndicatorIcons(
                    isCollected: effectiveIsCollected,
                    isRead: effectiveIsRead,
                    isPulled: isPulled,
                    isWishlisted: effectiveIsWishlisted,
                    size: CoverCaption.statusSize(compact: compact),
                    alignEnd: true,
                    shrinkToFit: true,
                  ),
          ),
        ),
      ),
    );
  }
}
