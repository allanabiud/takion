import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/publishers/providers/publisher_details_provider.dart";
import "package:takion/src/presentation/features/publishers/providers/publisher_series_list_provider.dart";
import "package:takion/src/presentation/features/series/widgets/series_grid.dart";
import "package:takion/src/presentation/features/series/widgets/series_list_tile.dart";
import "package:takion/src/presentation/shared/pages/catalog_list_screen.dart";

@RoutePage()
class PublisherSeriesScreen extends ConsumerWidget {
  const PublisherSeriesScreen({
    super.key,
    @pathParam required this.publisherId,
  });

  final int publisherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CatalogListScreen<SeriesList>(
      title: "Series",
      subtitle:
          ref.watch(publisherDetailsProvider(publisherId)).value?.name ?? "",
      unit: "series",
      pluralUnit: "series",
      sortContext: SortPreferenceContext.publisherSeries,
      sortItems: sortSeries,
      watchPage: (ref, page) => ref.watch(
        publisherSeriesProvider((publisherId: publisherId, page: page)),
      ),
      refresh: (ref, page) => ref
          .read(
            publisherSeriesProvider((
              publisherId: publisherId,
              page: page,
            )).notifier,
          )
          .refresh(),
      tileBuilder: (series, {required isFirst, required isLast}) =>
          SeriesListTile(series: series, isFirst: isFirst, isLast: isLast),
      gridBuilder: (series) => SliverSeriesGrid(series: series),
      emptyMessage: "No series yet",
      emptyIcon: Icons.collections_bookmark_outlined,
    );
  }
}
