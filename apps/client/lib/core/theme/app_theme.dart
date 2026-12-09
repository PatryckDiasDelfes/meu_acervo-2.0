import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? AppColors.darkCanvas : AppColors.ivory;
    final panel = dark ? AppColors.darkPanel : AppColors.creamPanel;
    final control = dark ? AppColors.darkControl : AppColors.creamControl;
    final ink = dark ? AppColors.darkInk : AppColors.navyInk;
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.greenPrimary,
      brightness: brightness,
    ).copyWith(
      primary: dark ? AppColors.greenPrimary : AppColors.oliveInk,
      onPrimary: dark ? AppColors.darkCanvas : Colors.white,
      primaryContainer: dark
          ? const Color(0xFF46552A)
          : const Color(0xFFE5EDC7),
      onPrimaryContainer: dark ? AppColors.darkInk : AppColors.oliveInk,
      secondary: dark ? AppColors.darkBlue : AppColors.blueSecondary,
      onSecondary: dark ? AppColors.darkCanvas : Colors.white,
      surface: canvas,
      onSurface: ink,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: panel,
      surfaceContainer: panel,
      surfaceContainerHigh: control,
      outlineVariant: dark
          ? const Color(0xFF41483A)
          : const Color(0xFFE5DFD0),
    );

    final base = ThemeData(
      colorScheme: colors,
      fontFamily: 'Inter',
      visualDensity: VisualDensity.standard,
      useMaterial3: true,
    );

    TextStyle? heading(TextStyle? style) => style?.copyWith(
      fontFamily: 'Space Grotesk',
      fontWeight: FontWeight.w700,
      color: ink,
      height: 1.15,
    );

    final text = base.textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );

    return base.copyWith(
      textTheme: text.copyWith(
        displaySmall: heading(text.displaySmall),
        headlineLarge: heading(text.headlineLarge),
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
        titleMedium: heading(text.titleMedium),
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: heading(text.titleLarge),
      ),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: control,
        selectedColor: colors.primaryContainer,
        labelStyle: TextStyle(color: ink),
        secondaryLabelStyle: TextStyle(color: colors.onPrimaryContainer),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: canvas,
        indicatorColor: colors.primaryContainer,
        height: 72,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: panel,
        indicatorColor: colors.primaryContainer,
        selectedIconTheme: IconThemeData(
          color: colors.onPrimaryContainer,
          size: 22,
        ),
        unselectedIconTheme: IconThemeData(
          color: colors.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: TextStyle(
          color: ink,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: colors.onSurfaceVariant,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
