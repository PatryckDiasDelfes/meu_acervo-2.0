import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('usa Snapchat como padrão e persiste a escolha localmente', () async {
    final controller = await ThemeController.load();
    expect(controller.selected, AppearanceTheme.snapchat);

    await controller.select(AppearanceTheme.claro);
    final reloaded = await ThemeController.load();
    expect(reloaded.selected, AppearanceTheme.claro);

    controller.dispose();
    reloaded.dispose();
  });

  test('migra preferências legadas de claro e escuro', () async {
    SharedPreferences.setMockInitialValues({'appearance_theme': 'light'});
    final legacyLight = await ThemeController.load();
    expect(legacyLight.selected, AppearanceTheme.instagram2016);
    legacyLight.dispose();

    SharedPreferences.setMockInitialValues({'appearance_theme': 'dark'});
    final legacyDark = await ThemeController.load();
    expect(legacyDark.selected, AppearanceTheme.snapchat);
    legacyDark.dispose();
  });

  test('mantém três paletas distintas e Snapchat com preto puro', () {
    final snapchat = AppTheme.snapchat();
    final instagram = AppTheme.instagram2016();
    final claro = AppTheme.claro();

    expect(snapchat.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(snapchat.colorScheme.primary, const Color(0xFFFFFC00));
    expect(
      snapchat.colorScheme.surfaceContainerLowest,
      const Color(0xFF0A0A0A),
    );
    expect(
      snapchat.colorScheme.surfaceContainer,
      const Color(0xFF181818),
    );
    expect(
      snapchat.colorScheme.surfaceContainerHighest,
      const Color(0xFF2A2A2A),
    );
    expect(
      snapchat.colorScheme.outlineVariant,
      const Color(0xFF424242),
    );
    expect(instagram.scaffoldBackgroundColor, const Color(0xFFFFFBD3));
    expect(claro.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
  });
}
