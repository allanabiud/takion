import "dart:math" as math;

import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/series/widgets/series_card.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// Series as covers, each with how much of it is read, for a list that can
/// also show them as rows of [SeriesListTile]s.
class SliverSeriesGrid extends StatelessWidget {
  const SliverSeriesGrid({
    super.key,
    required this.series,
    this.tallyFor,
    this.countsOwned = false,
    this.showProgress = true,
    this.footerFor,
    this.onTap,
  });

  final List<SeriesList> series;

  /// What a page counts in place of the whole series, as in the rows.
  final SeriesTally? Function(SeriesList series)? tallyFor;
  final bool countsOwned;

  /// Whether each shows how much of it is read.
  final bool showProgress;

  /// A line of its own in place of how much is read, such as how many are on
  /// the wishlist.
  final Widget? Function(SeriesList series)? footerFor;

  /// What a tap does instead of opening the series.
  final VoidCallback Function(SeriesList series)? onTap;

  /// The height of the line under the name.
  static double footerHeightOf(BuildContext context) =>
      math.max(18, MediaQuery.textScalerOf(context).scale(14) * 1.45);

  @override
  Widget build(BuildContext context) {
    final hasFooter = showProgress || footerFor != null;
    // The longest names decide how tall the cards are.
    final longest = ([
      ...series,
    ]..sort((a, b) => b.name.length - a.name.length)).take(4);
    return SliverCoverGrid(
      itemCount: series.length,
      heightFor: (context, width) => SeriesCard.heightFor(
        context,
        series: longest,
        width: width,
        footerHeight: hasFooter ? footerHeightOf(context) : 0,
      ),
      itemBuilder: (context, index, width) {
        final item = series[index];
        return Consumer(
          key: ValueKey(item.id),
          builder: (context, ref, _) {
            final footer =
                footerFor?.call(item) ??
                (showProgress
                    ? seriesProgressLine(
                        ref,
                        series: item,
                        tally: tallyFor?.call(item),
                        countsOwned: countsOwned,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      )
                    : null);
            return SeriesCard(
              series: item,
              width: width,
              onTap:
                  onTap?.call(item) ??
                  () => context.pushRoute(
                    SeriesDetailsRoute(
                      seriesId: item.id,
                      initialImageUrl: item.coverImage,
                    ),
                  ),
              footer: hasFooter
                  ? SizedBox(
                      height: footerHeightOf(context),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: footer ?? const SizedBox.shrink(),
                      ),
                    )
                  : null,
            );
          },
        );
      },
    );
  }
}
