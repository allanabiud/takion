import "package:freezed_annotation/freezed_annotation.dart";
import "package:takion/src/domain/catalog/entities/entities.dart";

part "issue_list.freezed.dart";

@freezed
abstract class IssueList with _$IssueList {
  const factory IssueList({
    int? id,
    required String name,
    required String number,
    required Series? series,
    required DateTime? coverDate,
    required DateTime? storeDate,
    required String? image,
    required DateTime? modified,
  }) = _IssueList;
}

extension IssueListTitle on IssueList {
  /// The series and number, such as "Storm #12".
  String get displayTitle {
    final seriesName = series?.name.trim() ?? "";
    if (seriesName.isEmpty) return name;
    return number.trim().isEmpty ? seriesName : "$seriesName #$number";
  }
}
