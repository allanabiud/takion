import "dart:convert";

import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/sharing/reading_list_sharing_service.dart";
import "package:takion/src/domain/entities.dart";

void main() {
  final list = LocalReadingList(
    id: "list-1",
    title: "Batman: Year One / Two?",
    description: "Start here",
    isOrdered: true,
    contentType: ListContentType.issue,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    items: [
      LocalReadingListItem(
        targetId: "issue-5",
        isSeries: false,
        role: ItemRole.prologue,
        isRead: true,
        seriesName: "Batman",
        issueNumber: "404",
        seriesId: 2,
        coverDate: DateTime(1987, 2),
      ),
    ],
  );

  ReadingListFileException? errorOf(Object? json) {
    try {
      ReadingListSharingService.decode(jsonEncode(json));
      return null;
    } on ReadingListFileException catch (e) {
      return e;
    }
  }

  test("a shared list comes back the same, but unread", () {
    final decoded = ReadingListSharingService.decode(
      ReadingListSharingService.encode(list),
    );
    expect(decoded.title, list.title);
    expect(decoded.description, list.description);
    expect(decoded.items, [list.items.single.copyWith(isRead: false)]);
  });

  test("files from before the format was named still open", () {
    final decoded = ReadingListSharingService.decode(jsonEncode(list.toJson()));
    expect(decoded.items, hasLength(1));
  });

  test("other files are refused with a reason", () {
    expect(errorOf([1, 2])?.message, "This is not a reading list file");
    expect(errorOf({"tables": {}})?.message, "This is not a reading list file");
    expect(
      errorOf({...list.toJson(), "version": 99})?.message,
      contains("newer version"),
    );
    expect(
      errorOf({...list.toJson(), "isOrdered": "yes"})?.message,
      "This file is damaged",
    );
    expect(
      errorOf({
        ...list.toJson(),
        "items": [
          {"targetId": "issue-0"},
          {"targetId": "nonsense"},
        ],
      })?.message,
      "This file is damaged",
    );
  });

  test("the file name works on any phone", () {
    expect(
      ReadingListSharingService.fileNameOf(list),
      "Batman_Year_One_Two.takion",
    );
    expect(
      ReadingListSharingService.fileNameOf(list.copyWith(title: "火の鳥")),
      "火の鳥.takion",
    );
    expect(
      ReadingListSharingService.fileNameOf(list.copyWith(title: "???")),
      "reading_list.takion",
    );
  });
}
