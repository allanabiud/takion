import "dart:convert";
import "dart:io";

import "package:file_picker/file_picker.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:path_provider/path_provider.dart";
import "package:share_plus/share_plus.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/domain/entities.dart";
import "package:uuid/uuid.dart";

final readingListSharingServiceProvider = Provider(
  (ref) => const ReadingListSharingService(),
);

/// Why a file is not a reading list, in words for the user.
class ReadingListFileException implements Exception {
  const ReadingListFileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Saves reading lists as `.takion` files, and reads them back.
class ReadingListSharingService {
  const ReadingListSharingService();

  static const _format = "takion-reading-list";
  static const _version = 1;
  static const _maxFileSize = 10 * 1024 * 1024;

  Future<void> shareReadingList(LocalReadingList list) async {
    final directory = await getTemporaryDirectory();
    final file = File("${directory.path}/${fileNameOf(list)}");
    await file.writeAsString(encode(list));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: list.title),
    );
  }

  /// Null when no file was chosen.
  Future<LocalReadingList?> pickReadingList() async {
    final picked = await FilePicker.pickFile(
      type: FileType.any, // .takion may not be a recognized extension.
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.length > _maxFileSize) {
      throw const ReadingListFileException("This file is too large");
    }
    try {
      return decode(utf8.decode(bytes));
    } on FormatException catch (e) {
      AppLogger.debug("Not a reading list file", error: e);
      throw const ReadingListFileException("This is not a reading list file");
    }
  }

  static String fileNameOf(LocalReadingList list) {
    final name = list.title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]+'), "")
        .trim()
        .replaceAll(RegExp(r"\s+"), "_");
    final short = String.fromCharCodes(name.runes.take(60));
    return "${short.isEmpty ? "reading_list" : short}.takion";
  }

  static String encode(LocalReadingList list) => jsonEncode({
    "format": _format,
    "version": _version,
    ...list.toJson(),
    "items": [
      // What the sender has read says nothing about who opens the file.
      for (final item in list.items) item.copyWith(isRead: false).toJson(),
    ],
  });

  /// Reads a list from a file. Older files do not say their format.
  static LocalReadingList decode(String content) {
    final json = jsonDecode(content);
    if (json is! Map<String, dynamic> ||
        (json["format"] ?? _format) != _format ||
        json["items"] is! List) {
      throw const ReadingListFileException("This is not a reading list file");
    }
    if (json["version"] case final num version when version > _version) {
      throw const ReadingListFileException(
        "This file was made by a newer version of Takion",
      );
    }

    final LocalReadingList list;
    try {
      list = LocalReadingList.fromJson(json);
    } on TypeError {
      throw const ReadingListFileException("This file is damaged");
    }
    final isSeriesList = list.contentType == ListContentType.series;
    final target = RegExp(
      isSeriesList ? r"^series-[1-9]\d*$" : r"^issue-[1-9]\d*$",
    );
    final items = [
      for (final item in list.items)
        if (item.isSeries == isSeriesList && target.hasMatch(item.targetId))
          item.copyWith(isRead: false),
    ];
    if (items.isEmpty && list.items.isNotEmpty) {
      throw const ReadingListFileException("This file is damaged");
    }

    final now = DateTime.now();
    final title = list.title.trim();
    return list.copyWith(
      id: list.id.isEmpty ? const Uuid().v4() : list.id,
      title: title.isEmpty ? "Imported list" : title,
      items: items,
      createdAt: now,
      updatedAt: now,
    );
  }
}
