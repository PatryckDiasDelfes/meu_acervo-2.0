import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/library_display_store.dart';

class DisplayPreferences implements LibraryDisplayStore {
  DisplayPreferences(this.account, {SharedPreferencesAsync? preferences})
    : _injected = preferences;
  final String account;
  final SharedPreferencesAsync? _injected;
  late final _prefs = _injected ?? SharedPreferencesAsync();
  String get _gridKey => 'collection_grid_$account';
  String get _columnsKey => '${_gridKey}_columns';
  String get _shortcutKey => 'shortcut_$account';
  String get _descendingKey => 'collection_descending_$account';
  String get _collectionKey => 'collection_initial_$account';
  @override
  Future<bool?> readDescending() => _prefs.getBool(_descendingKey);
  @override
  Future<String?> readCollection() => _prefs.getString(_collectionKey);
  @override
  Future<void> writeDescending(bool value) =>
      _prefs.setBool(_descendingKey, value);
  @override
  Future<void> writeCollection(String value) =>
      _prefs.setString(_collectionKey, value);
  @override
  Future<bool?> readGrid() => _prefs.getBool(_gridKey);
  @override
  Future<int?> readColumns() => _prefs.getInt(_columnsKey);
  @override
  Future<String?> readShortcut() => _prefs.getString(_shortcutKey);
  @override
  Future<void> writeGrid(bool value) => _prefs.setBool(_gridKey, value);
  @override
  Future<void> writeColumns(int value) => _prefs.setInt(_columnsKey, value);
  @override
  Future<void> writeShortcut(String value) =>
      _prefs.setString(_shortcutKey, value);
}
