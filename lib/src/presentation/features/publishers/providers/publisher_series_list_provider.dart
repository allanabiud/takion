import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/durations.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/providers.dart";

typedef PublisherSeriesArgs = ({int publisherId, int page});

final publisherSeriesProvider = AsyncNotifierProvider.autoDispose
    .family<
      PublisherSeriesNotifier,
      CatalogPage<SeriesList>,
      PublisherSeriesArgs
    >(PublisherSeriesNotifier.new);

class PublisherSeriesNotifier extends AsyncNotifier<CatalogPage<SeriesList>> {
  PublisherSeriesNotifier(this.args);

  final PublisherSeriesArgs args;

  @override
  Future<CatalogPage<SeriesList>> build() {
    ref.keepAliveFor(AppDurations.defaultKeepAlive);
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    return ref
        .watch(catalogRepositoryProvider)
        .getPublisherSeriesList(
          args.publisherId,
          page: args.page,
          cancelToken: cancelToken,
        );
  }

  /// Asks Metron again, also when the page is stored.
  Future<void> refresh() async {
    final page = await ref
        .read(catalogRepositoryProvider)
        .getPublisherSeriesList(
          args.publisherId,
          page: args.page,
          forceRefresh: true,
        );
    if (ref.mounted) state = AsyncData(page);
  }
}
