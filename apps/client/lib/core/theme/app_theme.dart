import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? AppColors.darkCanvas : AppColors.canvas;
    final panel = dark ? AppColors.darkPanel : AppColors.surfaceLow;
    final control = dark ? AppColors.darkControl : AppColors.surfaceHigh;
    final ink = dark ? AppColors.darkInk : AppColors.onCanvas;

    final colors =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xFFB8D23C) : AppColors.primary,
          onPrimary: dark ? AppColors.darkCanvas : AppColors.onPrimary,
          primaryContainer: dark
              ? const Color(0xFF8EA604)
              : AppColors.primaryContainer,
          onPrimaryContainer: dark
              ? AppColors.onPrimaryContainer
              : AppColors.onPrimaryContainer,
          secondary: dark ? AppColors.darkBlue : AppColors.secondary,
          onSecondary: dark ? AppColors.darkCanvas : AppColors.onSecondary,
          secondaryContainer: dark
              ? const Color(0xFF323E9F)
              : AppColors.secondaryContainer,
          onSecondaryContainer: dark
              ? const Color(0xFFABB3FF)
              : AppColors.onSecondaryContainer,
          error: dark ? const Color(0xFFFFB4AB) : AppColors.error,
          surface: canvas,
          onSurface: ink,
          surfaceContainerLowest: dark
              ? const Color(0xFF100F00)
              : AppColors.surfaceLowest,
          surfaceContainerLow: panel,
          surfaceContainer: dark
              ? const Color(0xFF222101)
              : AppColors.surfaceContainer,
          surfaceContainerHigh: control,
          surfaceContainerHighest: dark
              ? const Color(0xFF373612)
              : AppColors.surfaceHighest,
          onSurfaceVariant: dark
              ? const Color(0xFFC6C8B0)
              : AppColors.onSurfaceVariant,
          outline: dark ? const Color(0xFF90937C) : AppColors.outline,
          outlineVariant: dark
              ? const Color(0xFF464836)
              : AppColors.outlineVariant,
        );

    final base = ThemeData(
      colorScheme: colors,
      // Fontes locais existentes; os pesos e a hierarquia seguem a referência.
      fontFamily: 'Inter',
      visualDensity: VisualDensity.standard,
      useMaterial3: true,
    );

    TextStyle? heading(TextStyle? style) => style?.copyWith(
      fontFamily: 'Space Grotesk',
      fontWeight: FontWeight.w700,
      color: ink,
      height: 1.15,
      letterSpacing: -0.35,
    );

    final text = base.textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return base.copyWith(
      textTheme: text.copyWith(
        displayLarge: heading(text.displayLarge),
        displayMedium: heading(text.displayMedium),
        displaySmall: heading(text.displaySmall),
        headlineLarge: heading(text.headlineLarge),
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
        titleMedium: heading(text.titleMedium)
            ?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: heading(text.titleSmall)
            ?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: text.bodyLarge?.copyWith(color: ink, height: 1.45),
        bodyMedium: text.bodyMedium?.copyWith(color: ink, height: 1.4),
        bodySmall: text.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
          height: 1.35,
        ),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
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
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: shape,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: shape,
          side: BorderSide(color: colors.outlineVariant),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: shape,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 0,
        shape: shape,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.onSurfaceVariant,
        textColor: ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.surfaceContainerHigh,
        circularTrackColor: colors.surfaceContainerHigh,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: panel,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: control,
        selectedColor: colors.primaryContainer,
        labelStyle: TextStyle(color: ink, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(color: colors.onPrimaryContainer),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: canvas,
        indicatorColor: colors.primaryContainer,
        height: 76,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            color: states.contains(WidgetState.selected)
                ? ink
                : colors.onSurfaceVariant,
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
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.darkControl : AppColors.onCanvas,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
