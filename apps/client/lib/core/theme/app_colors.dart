import 'package:material_ui/material_ui.dart';

/// Tokens visuais alinhados às telas de referência em /base.
abstract final class AppColors {
  // Identidade principal da referência.
  static const primary = Color(0xFF566500);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF8EA604);
  static const onPrimaryContainer = Color(0xFF181E00);

  static const secondary = Color(0xFF0D1B82);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFDFE0FF);
  static const onSecondaryContainer = Color(0xFF000A64);

  static const canvas = Color(0xFFFFFBD3);
  static const onCanvas = Color(0xFF121629);
  static const surface = Color(0xFFFFFBD3);
  static const surfaceLowest = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFFAF6C2);
  static const surfaceContainer = Color(0xFFF4F0BD);
  static const surfaceHigh = Color(0xFFEEEAB7);
  static const surfaceHighest = Color(0xFFE8E5B2);

  static const onSurfaceVariant = Color(0xFF5D604C);
  static const outline = Color(0xFF767964);
  static const outlineVariant = Color(0xFFC6C8B0);
  static const error = Color(0xFFBA1A1A);

  // Compatibilidade com componentes legados que ainda usam os nomes V1.
  static const greenPrimary = primaryContainer;
  static const blueSecondary = secondary;
  static const ivory = canvas;
  static const oliveInk = primary;
  static const creamPanel = surfaceLow;
  static const creamControl = surfaceHigh;
  static const navyInk = onCanvas;

  // Superfícies escuras equivalentes à referência.
  static const darkCanvas = Color(0xFF151400);
  static const darkPanel = Color(0xFF1E1D00);
  static const darkControl = Color(0xFF2C2B08);
  static const darkInk = Color(0xFFE8E5B2);
  static const darkBlue = Color(0xFFBCC2FF);
}
