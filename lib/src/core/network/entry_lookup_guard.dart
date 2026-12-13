import "dart:math";

import "package:clock/clock.dart";
import "package:dio/dio.dart";

/// [Zone] key for a `bool Function()` that says whether the page that asked is
/// still open. Stepping quickly past comics then only asks for the last one.
const isWantedZoneKey = #takion_is_wanted;

/// Thrown instead of sending a request that would look like walking through
/// Metron's entries.
class EntryLookupLimitException implements Exception {
  const EntryLookupLimitException(this.retryAt);

  final DateTime retryAt;

  /// The exception inside [error], if that is why a request was not sent.
  static EntryLookupLimitException? of(Object? error) => switch (error) {
    final EntryLookupLimitException limit => limit,
    DioException(error: final EntryLookupLimitException limit) => limit,
    _ => null,
  };

  @override
  String toString() => "Too many entries looked up, wait until $retryAt";
}

/// Keeps the app from asking Metron for one entry after another by ID.
///
/// Metron bans clients that do so for days, because that is what scrapers do:
/// its rules count about 15 numbered pages in ten minutes. Requests the app
/// makes on its own, such as for missing covers, stay well under that. Pages
/// that the user opens have more room.
class EntryLookupGuard {
  static const window = Duration(minutes: 10);
  static const maxAutomatic = 8;
  static const maxTotal = 40;
  static const maxAutomaticPerDay = 150;

  static const _day = Duration(days: 1);
  static final _entryPath = RegExp(
    r"(?:^|/)(?:arc|character|creator|imprint|issue|publisher|reading_list|"
    r"series|team|universe)/\d+(?:/|$)",
  );

  /// When lookups were made, in milliseconds since the epoch.
  final List<int> _automatic = [];
  final List<int> _opened = [];

  static bool isEntryLookup(RequestOptions options) =>
      options.method.toUpperCase() == "GET" &&
      _entryPath.hasMatch(options.uri.path);

  /// Counts a lookup, or throws if there were too many.
  void record({required bool isAutomatic}) {
    final now = clock.now();
    _prune(now);
    final since = now.subtract(window).millisecondsSinceEpoch;
    final recentAutomatic = _automatic.where((ms) => ms > since).toList();
    final recent = [...recentAutomatic, ..._opened.where((ms) => ms > since)]
      ..sort();

    if (recent.length >= maxTotal) {
      throw EntryLookupLimitException(
        _after(recent[recent.length - maxTotal], window),
      );
    }
    if (isAutomatic) {
      if (_automatic.length >= maxAutomaticPerDay) {
        throw EntryLookupLimitException(_after(_automatic.first, _day));
      }
      if (recentAutomatic.length >= maxAutomatic) {
        throw EntryLookupLimitException(
          _after(
            recentAutomatic[recentAutomatic.length - maxAutomatic],
            window,
          ),
        );
      }
    }
    (isAutomatic ? _automatic : _opened).add(now.millisecondsSinceEpoch);
  }

  static DateTime _after(int ms, Duration duration) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(duration);

  void _prune(DateTime now) {
    // A lookup from the future was stored before the clock was set back.
    final latest = now.millisecondsSinceEpoch;
    final dayAgo = now.subtract(_day).millisecondsSinceEpoch;
    final windowAgo = now.subtract(window).millisecondsSinceEpoch;
    _automatic.removeWhere((ms) => ms <= dayAgo || ms > latest);
    _opened.removeWhere((ms) => ms <= windowAgo || ms > latest);
  }

  Map<String, dynamic> toJson() => {
    "automatic": List.of(_automatic),
    "opened": List.of(_opened),
  };

  /// Adds the lookups of an earlier run of the app, so that restarting it does
  /// not start the count again.
  void restore(Map<String, dynamic>? json) {
    void merge(List<int> into, Object? stored) {
      if (stored is! List) return;
      final all = [...into, ...stored.whereType<int>()]..sort();
      into
        ..clear()
        ..addAll(all.skip(max(0, all.length - maxAutomaticPerDay)));
    }

    merge(_automatic, json?["automatic"]);
    merge(_opened, json?["opened"]);
  }
}
