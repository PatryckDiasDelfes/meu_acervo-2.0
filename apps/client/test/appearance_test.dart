import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/theme/app_colors.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';

void main() {
  test('preserva configurações antigas e distingue as cinco opções', () {
    expect(Appearance.decode('light'), Appearance.instagram);
    expect(Appearance.decode('dark'), Appearance.snapchat);
    for (final choice in Appearance.values) {
      expect(Appearance.decode(choice.stored), choice);
    }
  });
  test('fundos neutros mantêm a cor de ação das paletas originais', () {
    final white = AppTheme.light(), dark = AppTheme.dark();
    final legacyLight = AppTheme.light(instagram: true),
        legacyDark = AppTheme.dark(snapchat: true);
    expect(white.scaffoldBackgroundColor, Colors.white);
    expect(dark.scaffoldBackgroundColor, const Color(0xff121212));
    expect(legacyLight.scaffoldBackgroundColor, AppColors.canvas);
    expect(legacyDark.scaffoldBackgroundColor, AppColors.darkCanvas);
    expect(white.colorScheme.primary, legacyLight.colorScheme.primary);
    expect(dark.colorScheme.primary, legacyDark.colorScheme.primary);
  });
}
