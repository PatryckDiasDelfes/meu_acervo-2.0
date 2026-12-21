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

  test('usa Branco como padrão e persiste a escolha localmente', () async {
    final controller = await ThemeController.load();
    expect(controller.selected, AppearanceTheme.claro);

    await controller.select(AppearanceTheme.snapchat);
    final reloaded = await ThemeController.load();
    expect(reloaded.selected, AppearanceTheme.snapchat);

    controller.dispose();
    reloaded.dispose();
  });

  test('reabre no tema Escuro salvo pelo seletor', () async {
    final controller = await ThemeController.load();
    addTearDown(controller.dispose);
    await controller.select(AppearanceTheme.escuro);
    final reopened = await ThemeController.load();
    addTearDown(reopened.dispose);
    expect(reopened.selected, AppearanceTheme.escuro);
  });

  test('migra preferências legadas de claro e escuro', () async {
    SharedPreferences.setMockInitialValues({'appearance_theme': 'light'});
    final legacyLight = await ThemeController.load();
    expect(legacyLight.selected, AppearanceTheme.instagram2016);
    legacyLight.dispose();

    SharedPreferences.setMockInitialValues({'appearance_theme': 'dark'});
    final legacyDark = await ThemeController.load();
    expect(legacyDark.selected, AppearanceTheme.escuro);
    legacyDark.dispose();
  });

  test('mantém paletas distintas e Snapchat com identidade verde', () {
    final snapchat = AppTheme.snapchat();
    final instagram = AppTheme.instagram2016();
    final claro = AppTheme.claro();
    final escuro = AppTheme.escuro();

    expect(snapchat.brightness, Brightness.dark);
    expect(snapchat.colorScheme.primary, const Color(0xFF8FAD15));
    expect(snapchat.scaffoldBackgroundColor, const Color(0xFF101810));
    expect(escuro.brightness, Brightness.dark);
    expect(escuro.colorScheme.primary, const Color(0xFF9DB7FF));
    expect(escuro.scaffoldBackgroundColor, const Color(0xFF101418));
    expect(instagram.scaffoldBackgroundColor, const Color(0xFFFFFBD3));
    expect(claro.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
  });
}
