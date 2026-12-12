import "package:drift/drift.dart";
import "package:takion/src/data/common/drift/database.dart";

/// Metron has no series images, so a series is shown with the cover of its
/// first issue that has one. [seriesId] can be a constant or another table's
/// column.
JoinedSelectStatement<HasResultSet, dynamic> selectSeriesCover(
  AppDatabase db,
  $MetronIssuesTable issues,
  Expression<int> seriesId,
) => db.selectOnly(issues)
  ..addColumns([issues.imageUrl])
  ..where(
    issues.seriesId.equalsExp(seriesId) &
        issues.imageUrl.isNotNull() &
        issues.imageUrl.equals("").not(),
  )
  ..orderBy([
    OrderingTerm(expression: issues.coverDate, nulls: NullsOrder.last),
    OrderingTerm(expression: issues.id),
  ])
  ..limit(1);

/// The stored cover of a joined series, or one worked out from its issues.
Expression<String> seriesCoverOrFallback(
  AppDatabase db,
  Expression<int> seriesId,
) => coalesce([
  db.metronSeries.computedCoverUrl,
  subqueryExpression<String>(
    selectSeriesCover(db, db.alias(db.metronIssues, "cover_issues"), seriesId),
  ),
]);
