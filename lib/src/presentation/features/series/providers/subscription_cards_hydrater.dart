import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Completes what is known about the subscribed series, a few on each visit.
///
/// The sync already stores the names, and covers are fetched for the cards on
/// screen. What is left are series without a name, and whether one has ended.
class SubscriptionCardsHydrater {
  SubscriptionCardsHydrater(this.ref);

  static const _maxPerVisit = 3;
  static const _statusAge = Duration(days: 30);

  final Ref ref;
  bool _isRunning = false;

  /// Fetches the details of [nameless] series, then asks which of the [quiet]
  /// ones have ended, at most once in [_statusAge] for each.
  Future<void> run({
    required Iterable<int> nameless,
    required Iterable<int> quiet,
  }) async {
    if (_isRunning ||
        ref.read(connectivityStatusProvider).value ==
            AppConnectivityStatus.offline) {
      return;
    }
    _isRunning = true;
    final repository = ref.read(metronRepositoryProvider);
    var left = _maxPerVisit;
    try {
      await runZoned(() async {
        for (final seriesId in nameless.take(left)) {
          await repository.getSeriesDetails(seriesId);
          left--;
        }
        for (final seriesId in quiet) {
          if (left <= 0) return;
          final hasAsked = await repository.refreshSeriesDetailsOlderThan(
            seriesId,
            _statusAge,
          );
          if (hasAsked) left--;
        }
      }, zoneValues: {backgroundZoneKey: true});
    } catch (error) {
      // The rest follows on another visit.
      AppLogger.debug("Subscriptions not completed", error: error);
    } finally {
      _isRunning = false;
    }
  }
}

final subscriptionCardsHydraterProvider = Provider<SubscriptionCardsHydrater>(
  SubscriptionCardsHydrater.new,
);
