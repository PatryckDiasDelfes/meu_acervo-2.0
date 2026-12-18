import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppearanceTheme { snapchat, escuro, instagram2016, claro }

class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences, this._selected);

  static const preferenceKey = 'appearance_theme';
  final SharedPreferences _preferences;
  AppearanceTheme _selected;
  AppearanceTheme get selected => _selected;

  static Future<ThemeController> load() async {
    final preferences = await SharedPreferences.getInstance();
    var selected = AppearanceTheme.snapchat;
    try {
      selected = switch (preferences.getString(preferenceKey)) {
        'snapchat' => AppearanceTheme.snapchat,
        'escuro' || 'dark' => AppearanceTheme.escuro,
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
      final saved = await _preferences.setString(preferenceKey, theme.name);
      if (!saved) throw StateError('Não foi possível salvar o tema.');
    } catch (_) {
      _selected = previous;
      notifyListeners();
      rethrow;
    }
  }
}
