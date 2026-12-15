import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'theme_controller.dart';

abstract final class AppTheme {
  static ThemeData light() => instagram2016();
  static ThemeData dark() => snapchat();

  static ThemeData instagram2016() => _build(Brightness.light);
  static ThemeData claro() => _build(Brightness.light, pureWhite: true);
  static ThemeData snapchat() => _build(Brightness.dark, snapchat: true);

  static ThemeData forAppearance(AppearanceTheme appearance) =>
      switch (appearance) {
        AppearanceTheme.snapchat => snapchat(),
        AppearanceTheme.instagram2016 => instagram2016(),
        AppearanceTheme.claro => claro(),
      };

  static ThemeData _build(
    Brightness brightness, {
    bool pureWhite = false,
    bool snapchat = false,
  }) {
    final dark = snapchat;
    final canvas = dark
        ? const Color(0xFF000000)
        : pureWhite
        ? const Color(0xFFFFFFFF)
        : AppColors.canvas;
    final panel = dark
        ? const Color(0xFF101010)
        : pureWhite
        ? const Color(0xFFF7F7F7)
        : AppColors.surfaceLow;
    final control = dark
        ? const Color(0xFF1D1D1D)
        : pureWhite
        ? const Color(0xFFF0F0F0)
        : AppColors.surfaceHigh;
    final ink = dark ? const Color(0xFFFFFFFF) : AppColors.onCanvas;

    final colors = ColorScheme.fromSeed(
          seedColor: dark ? const Color(0xFFFFFC00) : AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xFFFFFC00) : AppColors.primary,
          onPrimary: dark ? const Color(0xFF000000) : AppColors.onPrimary,
          primaryContainer: dark
              ? const Color(0xFFFFFC00)
              : AppColors.primaryContainer,
          onPrimaryContainer: dark
              ? const Color(0xFF000000)
              : AppColors.onPrimaryContainer,
          secondary: dark ? const Color(0xFFE5E5E5) : AppColors.secondary,
          onSecondary: dark ? const Color(0xFF000000) : AppColors.onSecondary,
          secondaryContainer: dark
              ? const Color(0xFF292929)
              : AppColors.secondaryContainer,
          onSecondaryContainer: dark
              ? const Color(0xFFFFFFFF)
              : AppColors.onSecondaryContainer,
          error: dark ? const Color(0xFFFFB4AB) : AppColors.error,
          surface: canvas,
          onSurface: ink,
          surfaceContainerLowest: dark
              ? const Color(0xFF0A0A0A)
              : AppColors.surfaceLowest,
          surfaceContainerLow: panel,
          surfaceContainer: dark
              ? const Color(0xFF181818)
              : AppColors.surfaceContainer,
          surfaceContainerHigh: control,
          surfaceContainerHighest: dark
              ? const Color(0xFF2A2A2A)
              : AppColors.surfaceHighest,
          onSurfaceVariant: dark
              ? const Color(0xFFBDBDBD)
              : AppColors.onSurfaceVariant,
          outline: dark ? const Color(0xFF777777) : AppColors.outline,
          outlineVariant: dark
              ? const Color(0xFF424242)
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
        backgroundColor: dark
            ? const Color(0xFF242424)
            : AppColors.onCanvas,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
