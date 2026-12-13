import "dart:convert";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";

/// The parts of the home page, in their usual order. The names are saved, so
/// do not change them.
enum HomeSection {
  trending("Trending", Icons.trending_up),
  continueReading("Continue reading", Icons.auto_stories_outlined),
  readingWeek("Your reading week", Icons.local_fire_department_outlined),
  thisWeek("Out this week", Icons.new_releases_outlined),
  suggestions("You might like", Icons.auto_awesome_outlined),
  browse("Browse Metron", Icons.explore_outlined),
  wishlist("On your wishlist", Icons.turned_in_not),
  nextWeek("Next week", Icons.event_outlined),
  readingList("Reading list to continue", Icons.list_alt_outlined, false);

  const HomeSection(this.title, this.icon, [this.isShownAtFirst = true]);

  final String title;
  final IconData icon;

  /// Whether it is on the page before the user changes anything.
  final bool isShownAtFirst;
}

typedef HomeSectionSetting = ({HomeSection section, bool isShown});

/// The order of the sections of the home page, and which of them are shown.
class HomeSectionsNotifier extends AsyncNotifier<List<HomeSectionSetting>> {
  static final List<HomeSectionSetting> initial = [
    for (final section in HomeSection.values)
      (section: section, isShown: section.isShownAtFirst),
  ];

  @override
  Future<List<HomeSectionSetting>> build() async => decode(
    await ref
        .watch(driftDatabaseProvider)
        .settingsDao
        .getString(SettingsKeys.homeSections),
  );

  /// Reads what was saved. Sections that are newer than that come after the
  /// one they usually follow.
  static List<HomeSectionSetting> decode(String? saved) {
    final settings = <HomeSectionSetting>[];
    try {
      for (final entry in jsonDecode(saved ?? "[]") as List) {
        final section = HomeSection.values.asNameMap()[(entry as Map)["id"]];
        if (section == null || settings.any((s) => s.section == section)) {
          continue;
        }
        settings.add((section: section, isShown: entry["shown"] != false));
      }
    } on Object {
      return initial;
    }
    if (settings.isEmpty) return initial;
    for (final (i, setting) in initial.indexed) {
      if (settings.any((s) => s.section == setting.section)) continue;
      final before = i == 0
          ? -1
          : settings.indexWhere((s) => s.section == initial[i - 1].section);
      settings.insert(before + 1, setting);
    }
    return settings;
  }

  Future<void> setShown(HomeSection section, {required bool isShown}) => _save([
    for (final setting in state.value ?? initial)
      setting.section == section
          ? (section: section, isShown: isShown)
          : setting,
  ]);

  /// [newIndex] is the place in the list without the one that moves.
  Future<void> move(int oldIndex, int newIndex) {
    final settings = [...state.value ?? initial];
    settings.insert(newIndex, settings.removeAt(oldIndex));
    return _save(settings);
  }

  Future<void> reset() => _save(initial);

  Future<void> _save(List<HomeSectionSetting> settings) async {
    state = AsyncData(settings);
    await ref
        .read(driftDatabaseProvider)
        .settingsDao
        .setString(
          SettingsKeys.homeSections,
          jsonEncode([
            for (final setting in settings)
              {"id": setting.section.name, "shown": setting.isShown},
          ]),
        );
  }
}

final homeSectionsProvider =
    AsyncNotifierProvider<HomeSectionsNotifier, List<HomeSectionSetting>>(
      HomeSectionsNotifier.new,
    );
