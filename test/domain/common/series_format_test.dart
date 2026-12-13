import "package:flutter_test/flutter_test.dart";
import "package:takion/src/data/catalog/dto/issue_list_dto.dart";
import "package:takion/src/data/catalog/dto/series_list_dto.dart";
import "package:takion/src/domain/common/series_format.dart";
import "package:takion/src/domain/entities.dart";

void main() {
  test("a collected edition has its format in the title, once", () {
    for (final (name, type, title) in [
      ("Absolute Batman", "Trade Paperback", "Absolute Batman TPB"),
      ("Absolute Batman", "Hardcover", "Absolute Batman HC"),
      ("Absolute Batman (2024)", "Hardcover", "Absolute Batman HC (2024)"),
      ("Absolute Batman TPB", "Trade Paperback", "Absolute Batman TPB"),
      ("Saga: The Hardcover", "Hardcover", "Saga: The Hardcover"),
      ("X-Men Omnibus", "Omnibus", "X-Men Omnibus"),
      ("X-Men", "Omnibus", "X-Men Omnibus"),
      ("Absolute Batman", "Single Issue", "Absolute Batman"),
      ("Absolute Batman", null, "Absolute Batman"),
      // Only whole words count.
      ("Watchcraft", "Hardcover", "Watchcraft HC"),
    ]) {
      expect(titleWithFormat(name, type), title);
      expect(titleWithFormat(title, type), title);
    }
  });

  test("a search leaves the format out", () {
    expect(withoutFormat("absolute batman tpb"), "absolute batman");
    expect(
      withoutFormat("Absolute Batman TPB (2024)"),
      "Absolute Batman (2024)",
    );
    expect(withoutFormat("TPB"), "TPB");
  });

  IssueList issue(String name) => IssueListDto.fromJson({
    "id": 1,
    "number": "1",
    "issue": name,
    "series": {
      "id": 5,
      "name": "Absolute Batman",
      "volume": 1,
      "year_began": 2024,
    },
  }).toEntity();

  test("two first issues of the same name can be told apart", () {
    expect(
      issue("Absolute Batman (2024) #1").displayTitle,
      "Absolute Batman #1",
    );
    expect(
      issue("Absolute Batman TPB (2025) #1").displayTitle,
      "Absolute Batman TPB #1",
    );
    expect(
      issue("Absolute Batman (2024) Digital Chapter #1").displayTitle,
      "Absolute Batman Digital #1",
    );
  });

  test("the name of a listed series has the format but not the year", () {
    String name(String series, String type) => SeriesListDto.fromJson({
      "id": 1,
      "series": series,
      "year_began": 2024,
      "series_type": {"id": 1, "name": type},
    }).series;

    expect(name("Saga (2024)", "Single Issue"), "Saga");
    expect(name("Saga TPB (2024)", "Trade Paperback"), "Saga TPB");
    expect(name("Saga (2024)", "Omnibus"), "Saga Omnibus");
  });
}
