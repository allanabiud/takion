import "dart:math" as math;

import "package:drift/native.dart";
import "package:flex_color_scheme/flex_color_scheme.dart" show FlexScheme;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/storage/drift_database_provider.dart";
import "package:takion/src/core/theme/accent_colors.dart";
import "package:takion/src/core/theme/app_accent.dart";
import "package:takion/src/core/theme/wallpaper_colors.dart";
import "package:takion/src/presentation/providers/appearance_provider.dart";
import "package:takion/src/presentation/shared/widgets/appearance_options.dart";

double _contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()];
  return (l.reduce(math.max) + 0.05) / (l.reduce(math.min) + 0.05);
}

void _expectReadable(String name, AccentColors colors) {
  for (final (mode, c) in [
    ("light", colors.scheme(Brightness.light)),
    ("dark", colors.scheme(Brightness.dark)),
    ("black", colors.scheme(Brightness.dark, trueBlack: true)),
  ]) {
    final text = {
      "primary": (c.onPrimary, c.primary),
      "primaryContainer": (c.onPrimaryContainer, c.primaryContainer),
      "secondary": (c.onSecondary, c.secondary),
      "secondaryContainer": (c.onSecondaryContainer, c.secondaryContainer),
      "tertiary": (c.onTertiary, c.tertiary),
      "tertiaryContainer": (c.onTertiaryContainer, c.tertiaryContainer),
      "error": (c.onError, c.error),
      "errorContainer": (c.onErrorContainer, c.errorContainer),
      "surface": (c.onSurface, c.surface),
      "muted text": (c.onSurfaceVariant, c.surfaceContainerHighest),
      "accent text": (c.primary, c.surfaceContainerHighest),
      "error text": (c.error, c.surfaceContainerHighest),
    };
    text.forEach((role, pair) {
      expect(
        _contrast(pair.$1, pair.$2),
        greaterThanOrEqualTo(4.5),
        reason: "$name, $mode, $role",
      );
    });
    expect(
      _contrast(c.outline, c.surfaceContainer),
      greaterThanOrEqualTo(3),
      reason: "$name, $mode, outline",
    );
  }
}

void main() {
  test("text is readable in every accent and mode", () {
    for (final accent in AppAccent.values) {
      _expectReadable(accent.label, accent.colors);
    }
  });

  test("text is readable with any wallpaper", () {
    for (var hue = 0; hue < 360; hue += 30) {
      for (final strength in [0.0, 0.3, 1.0]) {
        final color = HSVColor.fromAHSV(
          1,
          hue.toDouble(),
          strength,
          0.6,
        ).toColor().toARGB32();
        _expectReadable(
          "wallpaper $hue at $strength",
          AccentColors.fromWallpaper([color, color, color, color]),
        );
      }
    }
  });

  test("choices saved by earlier versions still work", () {
    expect(AppAccent.fromStorage(null), AppAccent.green);
    expect(AppAccent.fromStorage("${FlexScheme.sakura.index}"), AppAccent.pink);
    expect(
      AppAccent.fromStorage("${FlexScheme.blackWhite.index}"),
      AppAccent.mono,
    );
    expect(AppAccent.fromStorage("99999"), AppAccent.green);
    for (final accent in AppAccent.values) {
      expect(AppAccent.fromStorage(accent.name), accent);
    }
  });

  group("the picker", () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<ProviderContainer> pump(
      WidgetTester tester, {
      List<int>? wallpaper,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 900);
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        wallpaperColorsChannel,
        (_) async => wallpaper,
      );
      final container = ProviderContainer(
        overrides: [driftDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: AppearanceOptions()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets("offers the wallpaper and uses its colors", (tester) async {
      final container = await pump(
        tester,
        wallpaper: [0xFF8A5AA8, 0xFF7A7088, 0xFFA06070, 0xFF7A767C],
      );
      final before = container.read(appThemesProvider).dark.colorScheme.primary;

      await tester.tap(find.text("Wallpaper"));
      await tester.pumpAndSettle();

      expect(container.read(accentProvider).value, AppAccent.wallpaper);
      expect(
        await db.settingsDao.getString(SettingsKeys.accentScheme),
        "wallpaper",
      );
      expect(
        container.read(appThemesProvider).dark.colorScheme.primary,
        isNot(before),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets("hides the wallpaper where the phone has no colors", (
      tester,
    ) async {
      await db.settingsDao.setString(SettingsKeys.accentScheme, "wallpaper");
      final container = await pump(tester);

      expect(find.text("Wallpaper"), findsNothing);
      expect(
        container.read(appThemesProvider).dark.colorScheme.primary,
        AppAccent.green.colors.scheme(Brightness.dark).primary,
      );
    });
  });
}
