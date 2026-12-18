import "package:drift/drift.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/data/common/drift/database.dart";

class ReadingHistoryEntry {
  const ReadingHistoryEntry({
    required this.id,
    required this.issueId,
    required this.seriesId,
    required this.seriesName,
    required this.issueNumber,
    this.issueName,
    this.seriesVolume,
    this.seriesYearBegan,
    this.coverDate,
    this.storeDate,
    this.imageUrl,
    this.readAt,
    this.isCollected = false,
    this.rating,
    this.notes,
  });

  final String id;
  final int issueId;
  final int seriesId;
  final String seriesName;
  final String issueNumber;
  final String? issueName;
  final int? seriesVolume;
  final int? seriesYearBegan;
  final DateTime? coverDate;
  final DateTime? storeDate;
  final String? imageUrl;

  /// In local time, so that it falls on the day the user read it. Null when
  /// the date is not known.
  final DateTime? readAt;
  final bool isCollected;
  final int? rating;
  final String? notes;
}

/// Every reading session of the comics marked read, newest first. Sessions of
/// comics that were removed or marked unread since are left out, as they are
/// in the stats.
final readingHistoryProvider =
    StreamProvider.autoDispose<List<ReadingHistoryEntry>>((ref) {
      final db = ref.watch(driftDatabaseProvider);
      final query =
          db.select(db.libraryItems).join([
            leftOuterJoin(
              db.libraryReadLogs,
              db.libraryReadLogs.collectionItemId.equalsExp(db.libraryItems.id),
            ),
            leftOuterJoin(
              db.metronIssues,
              db.metronIssues.id.equalsExp(db.libraryItems.metronIssueId),
            ),
            leftOuterJoin(
              db.metronSeries,
              db.metronSeries.id.equalsExp(db.libraryItems.metronSeriesId),
            ),
          ])..where(
            db.libraryItems.isRead.equals(true) &
                db.libraryItems.deletedAt.isNull(),
          );

      return query.watch().map(
        (rows) => [
          for (final row in rows)
            _toEntry(
              row.readTable(db.libraryItems),
              row.readTableOrNull(db.libraryReadLogs),
              row.readTableOrNull(db.metronIssues),
              row.readTableOrNull(db.metronSeries),
            ),
        ]..sort(_newestFirst),
      );
    });

int _newestFirst(ReadingHistoryEntry a, ReadingHistoryEntry b) =>
    switch ((a.readAt, b.readAt)) {
      (final a?, final b?) => b.compareTo(a),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    };

/// A comic without sessions ([log] is null) is listed on the day it was first
/// read.
ReadingHistoryEntry _toEntry(
  LibraryItem item,
  LibraryReadLog? log,
  MetronIssue? issue,
  MetronSery? series,
) {
  DateTime? parse(String? date) => DateTime.tryParse(date ?? "");
  final readAt = log != null
      ? parse(log.readAt) ?? parse(log.createdAt)
      : parse(item.firstReadAt);

  return ReadingHistoryEntry(
    id: log?.id ?? "synth-${item.id}",
    issueId: item.metronIssueId,
    seriesId: item.metronSeriesId,
    seriesName: series?.name ?? "Unknown Series",
    issueNumber: issue?.number ?? "",
    issueName: issue?.issueName,
    seriesVolume: series?.volume,
    seriesYearBegan: series?.yearBegan,
    coverDate: parse(issue?.coverDate),
    storeDate: parse(issue?.storeDate),
    imageUrl: issue?.imageUrl,
    readAt: readAt?.toLocal(),
    isCollected: item.ownershipStatus == "owned",
    rating: item.rating,
    notes: log != null ? log.notes : item.notes,
  );
}
