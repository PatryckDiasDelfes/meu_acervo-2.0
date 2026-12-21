import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppearanceTheme { snapchat, escuro, instagram2016, claro }

class ThemeController extends ChangeNotifier {
  ThemeController(SharedPreferences preferences, this._selected)
    : _preferences = Future.value(preferences);

  ThemeController.start() : _selected = AppearanceTheme.claro;

  bool _disposed = false;
  int _selectionRevision = 0;

  static const preferenceKey = 'appearance_theme';
  Future<SharedPreferences>? _preferences;
  Future<SharedPreferences> get _store =>
      _preferences ??= SharedPreferences.getInstance();
  AppearanceTheme _selected;
  AppearanceTheme get selected => _selected;

  static Future<ThemeController> load() async {
    final controller = ThemeController.start();
    await controller.restore();
    return controller;
  }

  Future<void> restore() async {
    if (_disposed) return;
    final revision = _selectionRevision;
    try {
      final preferences = await _store;
      final selected = switch (preferences.getString(preferenceKey)) {
        'snapchat' => AppearanceTheme.snapchat,
        'escuro' || 'dark' => AppearanceTheme.escuro,
        'instagram2016' || 'light' => AppearanceTheme.instagram2016,
        _ => AppearanceTheme.claro,
      };
      if (_disposed ||
          revision != _selectionRevision ||
          selected == _selected) {
        return;
      }
      _selected = selected;
      notifyListeners();
    } catch (_) {
      // The white theme remains available when local preferences fail.
    }
  }

  Future<void> select(AppearanceTheme theme) async {
    if (_selected == theme) return;
    final revision = ++_selectionRevision;
    final previous = _selected;
    _selected = theme;
    notifyListeners();
    try {
      final saved = await (await _store).setString(preferenceKey, theme.name);
      if (!saved) throw StateError('Não foi possível salvar o tema.');
    } catch (_) {
      if (!_disposed && _selectionRevision == revision) {
        _selected = previous;
        notifyListeners();
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
