import "dart:async";
import "dart:convert";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/domain/common/content_sorting.dart";

/// The pages whose lists are switched from how they start, by their key. Each
/// page remembers its own choice, like its sort.
class ListLayoutNotifier extends Notifier<Set<String>> {
  /// Done once the stored choices are read, which a change waits for so it
  /// does not store over them.
  Future<void>? _loaded;

  /// Set before the stored choices are read, which then do not overwrite it.
  final Set<String> _changed = {};

  @override
  Set<String> build() {
    _loaded ??= Future.microtask(_hydrateFromStorage);
    return const {};
  }

  Future<void> _hydrateFromStorage() async {
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    final stored = <String>{};
    final raw = await dao.getString(SettingsKeys.listsAsCovers);
    if (raw != null) {
      try {
        stored.addAll((jsonDecode(raw) as List).whereType<String>());
      } on FormatException {
        // Every page starts again as it does at first.
      } on TypeError {
        // Every page starts again as it does at first.
      }
    } else if (await dao.getString(SettingsKeys.seriesIssuesAsGrid) == "true") {
      // The series page had its own setting before every list did.
      stored.add(ListLayoutKeys.of(SortPreferenceContext.seriesDetailsIssues));
    }
    if (!ref.mounted) return;
    state = {
      ...stored.where((key) => !_changed.contains(key)),
      ...state.where(_changed.contains),
    };
  }

  /// Switches the page with this key between covers and rows.
  void toggle(String key) {
    _changed.add(key);
    final next = {...state};
    if (!next.remove(key)) next.add(key);
    state = next;
    final dao = ref.read(driftDatabaseProvider).settingsDao;
    unawaited(
      _loaded?.then((_) async {
        if (!ref.mounted) return;
        await dao.setString(
          SettingsKeys.listsAsCovers,
          jsonEncode(state.toList()),
        );
      }),
    );
  }
}

final listLayoutProvider = NotifierProvider<ListLayoutNotifier, Set<String>>(
  ListLayoutNotifier.new,
);

/// Whether the page with this key shows covers.
final listAsCoversProvider = Provider.family<bool, String>(
  (ref, key) =>
      ref.watch(listLayoutProvider.select((s) => s.contains(key))) !=
      ListLayoutKeys.coversByDefault.contains(key),
);

/// Keys for [listAsCoversProvider].
abstract final class ListLayoutKeys {
  /// A page with a sort keeps its layout under the same name.
  static String of(SortPreferenceContext context) => context.storageKey;

  static const String favoriteIssues = "favorite_issues";
  static const String favoriteSeries = "favorite_series";
  static const String readingList = "reading_list";
  static const String orderedReadingList = "ordered_reading_list";

  /// Pages that start as covers. All others start as rows.
  static const Set<String> coversByDefault = {readingList};
}
