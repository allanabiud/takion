import "dart:async";

import "package:drift/drift.dart";
import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/request_priority.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/library/providers/collection_items_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class ContinueReadingSuggestion {
  const ContinueReadingSuggestion({
    required this.seriesId,
    required this.issue,
    required this.lastReadAt,
    this.readCount = 0,
    this.issueCount,
  });

  final int seriesId;
  final IssueList issue;
  final DateTime lastReadAt;

  /// Issues of the series that have been read.
  final int readCount;

  /// Issues in the whole series, when known.
  final int? issueCount;
}

/// How many series Metron may be asked about each time the suggestions are
/// made. Asking about all of them would look like a scraper.
class _Lookups {
  int _left = 2;

  bool use() => _left-- > 0;
}

const _homeContinueReadingPreviewLimit = 5;

Map<String, dynamic> _filterContinueReadingData(
  List<Map<String, dynamic>> itemsJson,
) {
  final collectedReadIndices = <int>[];
  final allReadIssueIds = <int>{};

  for (var i = 0; i < itemsJson.length; i++) {
    final item = itemsJson[i];
    final isRead = item["isRead"] as bool;
    final issueId = item["metronIssueId"] as int;
    if (isRead) {
      allReadIssueIds.add(issueId);
    }
    if (item["ownershipStatus"] == "owned" && isRead) {
      collectedReadIndices.add(i);
    }
  }

  final latestReadAtBySeries = <int, String>{};
  final latestReadIssueIdBySeries = <int, int>{};

  for (final idx in collectedReadIndices) {
    final item = itemsJson[idx];
    final seriesId = item["metronSeriesId"] as int;
    final issueId = item["metronIssueId"] as int;
    final firstReadAt = item["firstReadAt"] as String?;
    final updatedAt = item["updatedAt"] as String;
    final ts = firstReadAt ?? updatedAt;

    final existing = latestReadAtBySeries[seriesId];
    if (existing == null || ts.compareTo(existing) > 0) {
      latestReadAtBySeries[seriesId] = ts;
      latestReadIssueIdBySeries[seriesId] = issueId;
    }
  }

  final recentSeriesIds = latestReadAtBySeries.keys.toList()
    ..sort(
      (a, b) => latestReadAtBySeries[b]!.compareTo(latestReadAtBySeries[a]!),
    );

  return {
    "collectedReadIndices": collectedReadIndices,
    "allReadIssueIds": allReadIssueIds.toList(),
    "latestReadAtBySeries": latestReadAtBySeries.map(
      (k, v) => MapEntry(k.toString(), v),
    ),
    "latestReadIssueIdBySeries": latestReadIssueIdBySeries.map(
      (k, v) => MapEntry(k.toString(), v),
    ),
    "recentSeriesIds": recentSeriesIds,
  };
}

Future<IssueList?> _findNextUnreadIssueForSeries(
  Ref ref, {
  required int seriesId,
  required int lastReadIssueId,
  required Set<int> readIssueIds,
  required int? issueCount,
  required _Lookups lookups,
}) async {
  if (readIssueIds.isEmpty) return null;

  final db = ref.read(driftDatabaseProvider);

  // 1. Try local SQLite query first (sub-5ms)
  try {
    final localIssues =
        await (db.select(db.metronIssues)
              ..where((tbl) => tbl.seriesId.equals(seriesId))
              ..orderBy([
                (t) => OrderingTerm(
                  expression: const CustomExpression<double>(
                    "CAST(number AS REAL)",
                  ),
                  mode: OrderingMode.asc,
                ),
                (t) => OrderingTerm(
                  expression: t.storeDate,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();

    if (localIssues.isNotEmpty) {
      bool hasSeenLastRead = false;
      for (final issue in localIssues) {
        if (issue.id == lastReadIssueId) {
          hasSeenLastRead = true;
          continue;
        }
        if (hasSeenLastRead && !readIssueIds.contains(issue.id)) {
          final seriesRow = await (db.select(
            db.metronSeries,
          )..where((tbl) => tbl.id.equals(seriesId))).getSingleOrNull();

          return IssueList(
            id: issue.id,
            name: seriesRow?.name.trim().isNotEmpty == true
                ? seriesRow!.name
                : "Issue",
            number: issue.number,
            series: seriesRow != null
                ? Series(
                    id: seriesRow.id,
                    name: seriesRow.name,
                    volume: seriesRow.volume,
                    yearBegan: seriesRow.yearBegan,
                  )
                : null,
            image: issue.imageUrl,
            coverDate: issue.coverDate != null
                ? DateTime.tryParse(issue.coverDate!)
                : null,
            storeDate: issue.storeDate != null
                ? DateTime.tryParse(issue.storeDate!)
                : null,
            modified: issue.modified != null
                ? DateTime.tryParse(issue.modified!)
                : null,
          );
        }
      }
    }

    // Every comic of the series is stored, so there is no next one.
    if (issueCount != null &&
        issueCount > 0 &&
        localIssues.length >= issueCount) {
      return null;
    }
  } catch (e) {
    AppLogger.debug(
      "Local continue reading query fallback for series $seriesId: $e",
    );
  }

  // 2. Ask Metron about a few series that are not complete on the device.
  if (!lookups.use()) return null;
  try {
    final repository = ref.read(metronRepositoryProvider);
    final issuePage = await runZoned(
      () => repository.getSeriesIssueList(seriesId, page: 1),
      zoneValues: {backgroundZoneKey: true},
    );

    var hasSeenLastReadIssue = false;
    for (final issue in issuePage.results) {
      final issueId = issue.id;
      if (issueId == null) continue;
      if (issueId == lastReadIssueId) {
        hasSeenLastReadIssue = true;
        continue;
      }
      if (hasSeenLastReadIssue && !readIssueIds.contains(issueId)) {
        return issue;
      }
    }
  } catch (e) {
    AppLogger.debug(
      "Remote continue reading fallback failed for series $seriesId: $e",
    );
  }

  return null;
}

Future<List<ContinueReadingSuggestion>> _computeContinueReadingSuggestions(
  Ref ref, {
  int? limit,
}) async {
  final libraryItems = await ref.watch(allLibraryItemsProvider.future);
  if (libraryItems.isEmpty) return const [];

  final itemsJson = libraryItems
      .map(
        (item) => <String, dynamic>{
          "metronIssueId": item.metronIssueId,
          "metronSeriesId": item.metronSeriesId,
          "ownershipStatus": item.ownershipStatus.name,
          "isRead": item.isRead,
          "firstReadAt": item.firstReadAt?.toIso8601String(),
          "updatedAt": item.updatedAt.toIso8601String(),
        },
      )
      .toList(growable: false);

  final filtered = await compute(_filterContinueReadingData, itemsJson);

  final collectedReadIndices = (filtered["collectedReadIndices"] as List)
      .cast<int>();
  if (collectedReadIndices.isEmpty) return const [];

  final allReadIssueIds = (filtered["allReadIssueIds"] as List)
      .cast<int>()
      .toSet();

  final latestReadAtBySeries = (filtered["latestReadAtBySeries"] as Map).map(
    (k, v) => MapEntry(int.parse(k as String), DateTime.parse(v as String)),
  );
  final latestReadIssueIdBySeries =
      (filtered["latestReadIssueIdBySeries"] as Map).map(
        (k, v) => MapEntry(int.parse(k as String), v as int),
      );
  final recentSeriesIds = (filtered["recentSeriesIds"] as List).cast<int>();

  final readPerSeries = <int, Set<int>>{};
  for (final item in libraryItems) {
    if (!item.isRead) continue;
    readPerSeries
        .putIfAbsent(item.metronSeriesId, () => {})
        .add(item.metronIssueId);
  }
  final db = ref.read(driftDatabaseProvider);
  final seriesRows = await (db.select(
    db.metronSeries,
  )..where((t) => t.id.isIn(recentSeriesIds))).get();
  final issueCounts = {for (final row in seriesRows) row.id: row.issueCount};

  final lookups = _Lookups();
  Future<ContinueReadingSuggestion?> resolve(int seriesId) async {
    final lastReadIssueId = latestReadIssueIdBySeries[seriesId];
    if (lastReadIssueId == null) return null;
    final nextIssue = await _findNextUnreadIssueForSeries(
      ref,
      seriesId: seriesId,
      lastReadIssueId: lastReadIssueId,
      readIssueIds: allReadIssueIds,
      issueCount: issueCounts[seriesId],
      lookups: lookups,
    );
    if (nextIssue == null) return null;
    return ContinueReadingSuggestion(
      seriesId: seriesId,
      issue: nextIssue,
      lastReadAt: latestReadAtBySeries[seriesId]!,
      readCount: readPerSeries[seriesId]?.length ?? 0,
      issueCount: issueCounts[seriesId],
    );
  }

  final suggestions = <ContinueReadingSuggestion>[];
  for (final seriesId in recentSeriesIds) {
    if (suggestions.length >= (limit ?? recentSeriesIds.length) ||
        !ref.mounted) {
      break;
    }
    if (await resolve(seriesId) case final suggestion?) {
      suggestions.add(suggestion);
    }
  }
  return suggestions;
}

Future<List<ContinueReadingSuggestion>> _suggestions(
  Ref ref, {
  int? limit,
}) async {
  try {
    return await _computeContinueReadingSuggestions(ref, limit: limit);
  } catch (e) {
    AppLogger.error("Failed to compute continue reading", error: e);
    return const [];
  }
}

/// The few shown on Home.
final continueReadingSuggestionsProvider =
    FutureProvider<List<ContinueReadingSuggestion>>(
      (ref) => _suggestions(ref, limit: _homeContinueReadingPreviewLimit),
    );

final continueReadingAllSuggestionsProvider =
    FutureProvider.autoDispose<List<ContinueReadingSuggestion>>(_suggestions);
