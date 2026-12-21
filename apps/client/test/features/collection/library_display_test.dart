import 'package:meu_acervo/features/collection/data/local/display_preferences.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final grid = Completer<bool?>();
  final writes = <String, Object>{};
  @override
  Future<bool?> getBool(String key) => grid.future;
  @override
  Future<int?> getInt(String key) async => 99;
  @override
  Future<String?> getString(String key) async => '/perfil';
  @override
  Future<void> setBool(String key, bool value) async {
    writes[key] = value;
  }

  @override
  Future<void> setInt(String key, int value) async {
    writes[key] = value;
  }

  @override
  Future<void> setString(String key, String value) async {
    writes[key] = value;
  }
}

void main() {
  test(
    'leitura atrasada não sobrescreve nova escolha de layout, colunas e atalho',
    () async {
      final prefs = _Preferences();
      final display = LibraryDisplayController(
        DisplayPreferences('a', preferences: prefs),
      );
      final restore = display.restore({'/perfil'});
      await display.changeGrid(true);
      await display.changeColumns(2);
      await display.changeShortcut('/conta');
      prefs.grid.complete(false);
      expect(await restore, isFalse);
      expect(
        (display.grid, display.columns, display.shortcut),
        (true, 2, '/conta'),
      );
      expect(prefs.writes, {
        'collection_grid_a': true,
        'collection_grid_a_columns': 2,
        'shortcut_a': '/conta',
      });
    },
  );
  test('restauração limita colunas e rejeita atalho indisponível', () async {
    final prefs = _Preferences()..grid.complete(true);
    final display = LibraryDisplayController(
      DisplayPreferences('b', preferences: prefs),
    );
    expect(await display.restore({'/conta'}), isTrue);
    expect((display.grid, display.columns, display.shortcut), (true, 4, null));
  });
}
