import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppearanceTheme {
  snapchat,
  instagram2016,
  claro,
}

class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences, this._selected);

  static const preferenceKey = 'appearance_theme';
  final SharedPreferencesAsync _preferences;
  AppearanceTheme _selected;
  AppearanceTheme get selected => _selected;

  static Future<ThemeController> load() async {
    final preferences = SharedPreferencesAsync();
    var selected = AppearanceTheme.snapchat;
    try {
      selected = switch (await preferences.getString(preferenceKey)) {
        'snapchat' || 'dark' => AppearanceTheme.snapchat,
        'instagram2016' || 'light' => AppearanceTheme.instagram2016,
        'claro' => AppearanceTheme.claro,
        // A configuração automática antiga não deve trocar a identidade visual
        // escolhida pelo produto: ela migra para o tema padrão escuro.
        _ => AppearanceTheme.snapchat,
      };
    } catch (_) {
      // O tema padrão continua disponível sem armazenamento local.
    }
    return ThemeController(preferences, selected);
  }

  Future<void> select(AppearanceTheme theme) async {
    if (_selected == theme) return;
    final previous = _selected;
    _selected = theme;
    notifyListeners();
    try {
      await _preferences.setString(preferenceKey, theme.name);
    } catch (_) {
      _selected = previous;
      notifyListeners();
      rethrow;
    }
  }
}
