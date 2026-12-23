import 'package:meu_acervo/features/collection/data/local/display_preferences.dart';
import 'package:meu_acervo/features/collection/data/local/sync_history.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final grid = Completer<bool?>();
  final writes = <String, Object>{};
  @override
  Future<bool?> getBool(String key) async =>
      writes[key] as bool? ?? await grid.future;
  @override
  Future<int?> getInt(String key) async =>
      writes[key] as int? ??
      (key.startsWith('collection_last_sync_') ? null : 99);
  @override
  Future<String?> getString(String key) async =>
      writes[key] as String? ??
      (key.startsWith('shortcut_') ? '/perfil' : null);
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
      await display.changeDescending(true);
      prefs.grid.complete(false);
      expect(await restore, isFalse);
      expect(display.descending, isTrue);
      expect(
        (display.grid, display.columns, display.shortcut),
        (true, 2, '/conta'),
      );
      expect(prefs.writes, {
        'collection_grid_a': true,
        'collection_grid_a_columns': 2,
        'shortcut_a': '/conta',
        'collection_descending_a': true,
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

  test('reabre o acervo e as preferências apenas no perfil salvo', () async {
    final prefs = _Preferences()..grid.complete(false);
    final saved = LibraryDisplayController(
      DisplayPreferences('a', preferences: prefs),
    );
    await saved.changeGrid(true);
    await saved.changeColumns(4);
    await saved.changeDescending(true);
    await saved.rememberCollection('outro-acervo');

    final restored = LibraryDisplayController(
      DisplayPreferences('a', preferences: prefs),
    );
    await restored.restore(const {});
    expect(
      (restored.grid, restored.columns, restored.descending),
      (true, 4, true),
    );
    expect(await restored.initialCollection(), 'outro-acervo');
    expect(
      await LibraryDisplayController(
        DisplayPreferences('b', preferences: prefs),
      ).initialCollection(),
      isNull,
    );
  });

  test('última sincronização permanece no mesmo perfil após reabrir', () async {
    final prefs = _Preferences();
    final date = DateTime(2026, 12, 23, 13, 45);
    await SyncHistory('a', preferences: prefs).write(date);
    expect(await SyncHistory('a', preferences: prefs).read(), date);
    expect(await SyncHistory('b', preferences: prefs).read(), isNull);
  });
}
