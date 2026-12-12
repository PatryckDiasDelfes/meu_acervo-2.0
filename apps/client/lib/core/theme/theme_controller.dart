import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Appearance {
  white('Branco', ThemeMode.light),
  dark('Escuro', ThemeMode.dark),
  instagram('Instagram 2016', ThemeMode.light),
  snapchat('Snapchat', ThemeMode.dark),
  system('Automático', ThemeMode.system);

  const Appearance(this.label, this.mode);
  final String label;
  final ThemeMode mode;
  static Appearance decode(String? raw) => switch (raw) {
    'light' || 'instagram' => instagram,
    'dark' || 'snapchat' => snapchat,
    'white' => white,
    'neutralDark' => dark,
    _ => system,
  };
  String get stored => this == dark ? 'neutralDark' : name;
}

class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences, this._choice);
  static const preferenceKey = 'appearance_theme';
  final SharedPreferencesAsync _preferences;
  Appearance _choice;
  Appearance get choice => _choice;
  ThemeMode get mode => _choice.mode;

  static Future<ThemeController> load() async {
    final preferences = SharedPreferencesAsync();
    String? raw;
    try {
      raw = await preferences.getString(preferenceKey);
    } catch (_) {}
    return ThemeController(preferences, Appearance.decode(raw));
  }

  Future<void> select(Appearance choice) async {
    if (_choice == choice) return;
    await _preferences.setString(preferenceKey, choice.stored);
    _choice = choice;
    notifyListeners();
  }
}
