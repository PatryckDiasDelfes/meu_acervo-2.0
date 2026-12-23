import '../../domain/library_display_store.dart';

/// Local view preferences belong to the account that opened the workspace.
class LibraryDisplayController {
  LibraryDisplayController(this._preferences);
  final LibraryDisplayStore _preferences;
  bool grid = false, descending = false;
  bool _sortEdited = false;
  int columns = 3;
  String? shortcut;
  bool _gridEdited = false, _columnsEdited = false, _shortcutEdited = false;

  Future<bool> restore(Set<String> allowed) async {
    final (savedGrid, savedColumns, savedShortcut, savedDescending) = await (
      _read(() => _preferences.readGrid()),
      _read(() => _preferences.readColumns()),
      _read(() => _preferences.readShortcut()),
      _read(() => _preferences.readDescending()),
    ).wait;
    final before = (grid, columns, shortcut, descending);
    if (!_sortEdited && savedDescending != null) descending = savedDescending;
    if (!_gridEdited && savedGrid != null) grid = savedGrid;
    if (!_columnsEdited && savedColumns != null) {
      columns = savedColumns.clamp(2, 4);
    }
    if (!_shortcutEdited && allowed.contains(savedShortcut)) {
      shortcut = savedShortcut;
    }
    return before != (grid, columns, shortcut, descending);
  }

  Future<T?> _read<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  Future<String?> initialCollection() => _read(_preferences.readCollection);

  Future<void> rememberCollection(String id) =>
      _save(() => _preferences.writeCollection(id));

  Future<void> changeDescending(bool value) async {
    _sortEdited = true;
    descending = value;
    await _save(() => _preferences.writeDescending(value));
  }

  Future<void> _save(Future<void> Function() save) async {
    try {
      await save();
    } catch (_) {
      // Local storage is optional for browse preferences.
    }
  }

  Future<void> changeGrid(bool value) async {
    _gridEdited = true;
    grid = value;
    try {
      await _preferences.writeGrid(grid);
    } catch (_) {
      /* Keep this session's choice. */
    }
  }

  Future<void> changeColumns(int value) async {
    _columnsEdited = true;
    columns = value.clamp(2, 4);
    try {
      await _preferences.writeColumns(columns);
    } catch (_) {
      /* Keep this session's choice. */
    }
  }

  Future<void> changeShortcut(String route) async {
    _shortcutEdited = true;
    shortcut = route.isEmpty ? null : route;
    await _preferences.writeShortcut(route);
  }
}
