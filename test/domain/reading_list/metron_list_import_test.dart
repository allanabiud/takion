import "package:flutter_test/flutter_test.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/domain/reading_list/services/metron_list_import.dart";

void main() {
  IssueList issue(int id, {DateTime? store, DateTime? cover}) => IssueList(
    id: id,
    name: "Storm #$id",
    number: "$id",
    series: const Series(id: 1, name: "Storm", volume: 1, yearBegan: 2024),
    coverDate: cover,
    storeDate: store,
    image: null,
    modified: null,
  );

  List<int?> idsOf(List<IssueList> issues) => [for (final i in issues) i.id];

  test("an arc is read in the order its comics came out", () {
    expect(
      idsOf(
        inReleaseOrder([
          issue(3, store: DateTime(2024, 3)),
          issue(1, store: DateTime(2024)),
          issue(2, store: DateTime(2024)),
        ]),
      ),
      [1, 2, 3],
    );
    expect(
      idsOf(
        inReleaseOrder([
          issue(1),
          issue(3, store: DateTime(2020), cover: DateTime(2024, 3)),
          issue(2, cover: DateTime(2024, 2)),
        ]),
      ),
      [2, 3, 1],
    );
  });

  test("refreshing a followed arc keeps roles and adds new comics", () {
    const arc = ArcDetails(id: 9, name: "Blood Hunt");
    final first = readingListFromArc(arc, [
      issue(1, store: DateTime(2024)),
      issue(2, store: DateTime(2024, 2)),
    ]);
    final edited = first.copyWith(
      items: [
        first.items.first.copyWith(role: ItemRole.prologue),
        first.items.last,
      ],
    );

    final latest = readingListFromArc(arc, [
      issue(1, store: DateTime(2024)),
      issue(3, store: DateTime(2024, 3)),
    ], existing: edited);

    expect(latest.id, first.id);
    expect(latest.createdAt, first.createdAt);
    expect(latest.metronArcId, 9);
    expect(latest.items.map((i) => i.targetId), ["issue-1", "issue-3"]);
    expect(latest.items.first.role, ItemRole.prologue);
  });
}
