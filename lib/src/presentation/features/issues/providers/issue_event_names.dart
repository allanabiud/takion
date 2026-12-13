import "package:takion/src/data/common/drift/database.dart";

/// What the activity log shows about a comic.
typedef IssueEventNames = ({
  int? seriesId,
  String seriesName,
  String issueNumber,
  String? imageUrl,
});

/// The names as they are stored on the device. Lists, details and syncs all
/// store them, so logging something never needs a request to Metron.
Future<IssueEventNames> storedIssueNames(AppDatabase db, int issueId) async {
  final issue = await db.metronEntityDao.getIssue(issueId);
  final series = switch (issue?.seriesId) {
    final id? => await db.metronEntityDao.getSeries(id),
    null => null,
  };
  final name = series?.name.trim() ?? "";
  final number = issue?.number.trim() ?? "";
  return (
    seriesId: issue?.seriesId,
    seriesName: name.isEmpty ? "Unknown Series" : name,
    issueNumber: number.isEmpty ? "#$issueId" : number,
    imageUrl: issue?.imageUrl,
  );
}
