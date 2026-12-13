import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/issues/providers/issue_collection_status_provider.dart";
import "package:takion/src/presentation/features/issues/scrobble_sheet.dart";
import "package:takion/src/presentation/features/library/providers/favorites_provider.dart";
import "package:takion/src/presentation/features/library/providers/pulls_provider.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueCard extends ConsumerWidget {
  final int? issueId;
  final String? imageUrl;
  final String title;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double width;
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

  const IssueCard({
    super.key,
    this.issueId,
    this.imageUrl,
    required this.title,
    this.onTap,
    this.onLongPress,
    this.width = 120,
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
  });

  /// How tall a card this wide is under the longest of these titles.
  static double heightFor(
    BuildContext context, {
    required Iterable<String> titles,
    double width = 120,
  }) =>
      width / (2 / 3) +
      _captionGap +
      CoverCaption.heightFor(
        context,
        names: titles.map((title) => splitTitle(title).name),
        width: width,
      );

  static const double _captionGap = 6;

  /// "Saga #12" as its name and number, either of which can be empty.
  static ({String name, String number}) splitTitle(String title) {
    final match = RegExp(r"^(.*?)\s*(#\S+)$").firstMatch(title.trim());
    return match == null
        ? (name: title.trim(), number: "")
        : (name: match[1]!, number: match[2]!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:name, :number) = splitTitle(title);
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
      child: SizedBox(
        width: width,
        child: CoverHero(
          tag: id == null ? null : "issue-cover-$id",
          imageUrl: imageUrl,
          onTap: onTap,
          builder: (context, hero, onTap) => InkWell(
            onTap: onTap,
            onLongPress: effectiveOnLongPress,
            borderRadius: BorderRadius.circular(AppRadius.cover),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                hero(
                  EntityCover(
                    imageUrl: imageUrl,
                    placeholderLabel: initials(title),
                    isFavorite: isFavorite,
                    isRead: effectiveIsRead,
                    role: role,
                    syncStatus: effectiveSyncStatus,
                    cacheWidth: cacheWidth,
                  ),
                ),
                const SizedBox(height: _captionGap),
                CoverCaption(
                  compact: compact,
                  label: number,
                  name: name,
                  status: number.isEmpty && !hasStatus
                      ? null
                      : StatusIndicatorIcons(
                          isCollected: effectiveIsCollected,
                          isRead: effectiveIsRead,
                          isPulled: isPulled,
                          isWishlisted: effectiveIsWishlisted,
                          size: CoverCaption.statusSize(compact: compact),
                          alignEnd: true,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
