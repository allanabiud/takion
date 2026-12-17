import "dart:async";
import "dart:convert";

import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/domain/common/content_sorting.dart";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// The pages whose comics are grouped by publisher, by their sort key.
class GroupByPublisherNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    Future.microtask(_load);
    return const {};
  }

  Future<void> _load() async {
    final raw = await ref
        .read(driftDatabaseProvider)
        .settingsDao
        .getString(SettingsKeys.groupByPublisher);
    if (raw == null) return;
    try {
      state = {...(jsonDecode(raw) as List).whereType<String>()};
    } on FormatException {
      return;
    }
  }

  Future<void> toggle(SortPreferenceContext page) async {
    final key = page.storageKey;
    state = state.contains(key) ? ({...state}..remove(key)) : {...state, key};
    await ref
        .read(driftDatabaseProvider)
        .settingsDao
        .setString(SettingsKeys.groupByPublisher, jsonEncode([...state]));
  }
}

final groupByPublisherProvider =
    NotifierProvider<GroupByPublisherNotifier, Set<String>>(
      GroupByPublisherNotifier.new,
    );

/// The series of one week's list, sorted and joined so that equal lists ask
/// the same provider.
typedef SeriesPublishersQuery = ({DateTime week, bool foc, String seriesIds});

SeriesPublishersQuery seriesPublishersQuery(
  DateTime week,
  Iterable<int> seriesIds, {
  required bool foc,
}) => (
  week: week,
  foc: foc,
  seriesIds: ({...seriesIds}.toList()..sort()).join(","),
);

/// The publisher group of each series in a week's list that can be found out.
///
/// A list that cannot be loaded, often because Metron is busy with a sync, is
/// tried again a few times before the answer is given up as incomplete. The
/// answer is kept a while after the page closes, so that it is there at once
/// when the user comes back.
final seriesPublishersProvider = FutureProvider.autoDispose
    .family<SeriesPublishers, SeriesPublishersQuery>((ref, query) async {
      final cancelToken = CancelToken();
      final keep = ref.keepAlive();
      Timer? release;
      ref
        ..onCancel(() => release = Timer(_keepFor, keep.close))
        ..onResume(() => release?.cancel())
        ..onDispose(() {
          release?.cancel();
          cancelToken.cancel();
        });

      final repository = ref.watch(catalogRepositoryProvider);
      for (var attempt = 0; ; attempt++) {
        final result = await repository.getSeriesPublishers(
          [for (final id in query.seriesIds.split(",")) ?int.tryParse(id)],
          week: query.week,
          foc: query.foc,
          cancelToken: cancelToken,
        );
        if (result.isComplete || attempt >= _retries.length) return result;
        await Future<void>.delayed(_retries[attempt]);
        if (cancelToken.isCancelled) return result;
      }
    });

const _keepFor = Duration(minutes: 10);
const _retries = [Duration(seconds: 10), Duration(seconds: 30)];
