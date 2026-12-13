import "package:takion/src/domain/entities.dart";
import "package:uuid/uuid.dart";

/// A list on Metron as one in the library. With [existing], that list is
/// brought up to date and keeps what the user set in it.
LocalReadingList readingListFromMetron(
  MetronReadingListDetail detail,
  List<MetronReadingListItem> items, {
  LocalReadingList? existing,
}) {
  return _followed(
    existing: existing,
    title: detail.name,
    description: detail.desc,
    items: [
      for (final item in items)
        LocalReadingListItem(
          targetId: "issue-${item.issueId}",
          isSeries: false,
          role: ItemRole.standard,
          isRead: false,
          seriesName: item.seriesName,
          seriesVolume: item.seriesVolume,
          issueNumber: item.issueNumber,
          seriesId: item.seriesId,
          yearBegan: item.yearBegan,
          coverDate: item.coverDate,
          storeDate: item.storeDate,
        ),
    ],
  ).copyWith(
    metronSourceId: detail.id,
    metronAttributionSource: detail.attributionSource,
    metronAttributionUrl: detail.attributionUrl,
    metronImageUrl: detail.image,
    metronListType: detail.listType,
  );
}

/// A story arc as a reading list, in the order its comics came out.
LocalReadingList readingListFromArc(
  ArcDetails arc,
  List<IssueList> issues, {
  LocalReadingList? existing,
}) {
  return _followed(
    existing: existing,
    title: arc.name,
    description: arc.desc,
    items: [
      for (final issue in inReleaseOrder(issues))
        if (issue.id != null) localReadingListItemFromIssueList(issue),
    ],
  ).copyWith(
    metronArcId: arc.id,
    metronAttributionSource: "Story arc",
    metronAttributionUrl: arc.resourceUrl,
    metronImageUrl: arc.image,
  );
}

LocalReadingList _followed({
  required LocalReadingList? existing,
  required String title,
  required String? description,
  required List<LocalReadingListItem> items,
}) {
  final now = DateTime.now().toUtc();
  final before = {
    for (final item in existing?.items ?? const <LocalReadingListItem>[])
      item.targetId: item,
  };
  return LocalReadingList(
    id: existing?.id ?? const Uuid().v4(),
    title: title,
    description: description ?? "",
    isOrdered: true,
    contentType: ListContentType.issue,
    createdAt: existing?.createdAt ?? now,
    updatedAt: now,
    lastSyncedAt: now,
    items: [
      for (final item in items)
        item.copyWith(
          role: before[item.targetId]?.role ?? item.role,
          isRead: before[item.targetId]?.isRead ?? false,
        ),
    ],
  );
}

/// Sorts by release date, or by cover date when not all release dates are
/// known. Comics without a date come last, and ties keep their order.
List<IssueList> inReleaseOrder(List<IssueList> issues) {
  final hasStoreDates = issues.every((issue) => issue.storeDate != null);
  DateTime? dateOf(IssueList issue) =>
      hasStoreDates ? issue.storeDate : issue.coverDate;
  final indexed = issues.indexed.toList()
    ..sort((a, b) {
      final first = dateOf(a.$2);
      final second = dateOf(b.$2);
      final order = switch ((first, second)) {
        (final first?, final second?) => first.compareTo(second),
        (null, _?) => 1,
        (_?, null) => -1,
        (null, null) => 0,
      };
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, issue) in indexed) issue];
}
