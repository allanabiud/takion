import "package:flex_color_scheme/flex_color_scheme.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/accent_colors.dart";
import "package:takion/src/core/theme/app_accent.dart";
import "package:takion/src/core/theme/app_shapes.dart";

/// Builds the app's themes from an accent's colors.
abstract final class AppThemes {
  static ThemeData light({
    AccentColors? colors,
    AppSpacing spacing = AppSpacing.comfortable,
  }) => _build(
    (colors ?? AppAccent.green.colors).scheme(Brightness.light),
    spacing,
  );

  static ThemeData dark({
    AccentColors? colors,
    bool darkIsTrueBlack = false,
    AppSpacing spacing = AppSpacing.comfortable,
  }) => _build(
    (colors ?? AppAccent.green.colors).scheme(
      Brightness.dark,
      trueBlack: darkIsTrueBlack,
    ),
    spacing,
  );

  static ThemeData _build(ColorScheme scheme, AppSpacing spacing) {
    final base = FlexColorScheme(
      colorScheme: scheme,
      brightness: scheme.brightness,
      scaffoldBackground: scheme.surfaceContainerLowest,
      fontFamily: "Rubik",
      appBarBackground: scheme.surface.withValues(alpha: 0),
      subThemesData: const FlexSubThemesData(
        interactionEffects: true,
        blendOnColors: false,
        tintedDisabledControls: true,
        useM2StyleDividerInM3: true,
        adaptiveAppBarScrollUnderOff: FlexAdaptive.all(),
        tabBarDividerColor: Color(0x00000000),
        tabBarIndicatorWeight: 4,
        tabBarIndicatorTopRadius: 0,
        progressIndicatorYear2023: false,
        inputDecoratorSchemeColor: SchemeColor.primary,
        inputDecoratorIsFilled: true,
        inputDecoratorContentPadding: EdgeInsetsDirectional.fromSTEB(
          12,
          20,
          12,
          20,
        ),
        inputDecoratorBackgroundAlpha: 30,
        inputDecoratorBorderSchemeColor: SchemeColor.primary,
        inputDecoratorBorderType: FlexInputBorderType.outline,
        inputDecoratorRadius: AppRadius.cover,
        inputDecoratorUnfocusedBorderIsColored: true,
        inputDecoratorBorderWidth: 1.0,
        inputDecoratorFocusedBorderWidth: 2.0,
        inputDecoratorPrefixIconSchemeColor: SchemeColor.primary,
        inputDecoratorSuffixIconSchemeColor: SchemeColor.primary,
        listTileIconSchemeColor: SchemeColor.primary,
        alignedDropdown: true,
        appBarCenterTitle: false,
        navigationBarLabelTextStyle: TextStyle(fontSize: 14),
        navigationBarUnselectedIconSize: 26,
        navigationBarSelectedIconSize: 26,
        navigationBarIndicatorSchemeColor: SchemeColor.primaryContainer,
        navigationBarSelectedIconSchemeColor: SchemeColor.onPrimaryContainer,
        navigationBarBackgroundSchemeColor: SchemeColor.surfaceContainer,
        chipSchemeColor: SchemeColor.surfaceContainerHigh,
        chipSelectedSchemeColor: SchemeColor.primary,
        chipRadius: AppRadius.cover,
        cardRadius: AppRadius.group,
        dialogRadius: AppRadius.card,
        bottomSheetRadius: AppRadius.card,
        snackBarRadius: AppRadius.cover,
        popupMenuRadius: AppRadius.cover,
      ),
      visualDensity: spacing == AppSpacing.compact
          ? VisualDensity.comfortable
          : FlexColorScheme.comfortablePlatformDensity,
    ).toTheme;

    return base.copyWith(
      colorScheme: scheme,
      extensions: [spacing],
      textTheme: base.textTheme.copyWith(
        // The smallest text in the app.
        labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 12),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        variant: StyleVariant.material3Expressive,
        style: _buttonStyle,
      ),
      elevatedButtonTheme: const ElevatedButtonThemeData(
        variant: StyleVariant.material3Expressive,
        style: _buttonStyle,
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(
        variant: StyleVariant.material3Expressive,
        style: _buttonStyle,
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        iconTheme: const IconThemeData(size: 28),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          fontFamily: "Rubik",
          color: scheme.onSurface,
        ),
        actionsIconTheme: const IconThemeData(size: 30),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Icon(Icons.check)
              : null,
        ),
      ),
      tabBarTheme: base.tabBarTheme.copyWith(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 70),
        extendedTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          fontFamily: "Rubik",
        ),
        iconSize: 30,
      ),
    );
  }

  /// Buttons take their shape, and the way it changes when pressed, from the
  /// expressive variant.
  static const _buttonStyle = ButtonStyle(
    textStyle: WidgetStatePropertyAll(
      TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFamily: "Rubik"),
    ),
  );
}
