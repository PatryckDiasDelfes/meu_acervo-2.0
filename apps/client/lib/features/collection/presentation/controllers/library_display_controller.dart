import '../../domain/library_display_store.dart';

/// Local view preferences belong to the account that opened the workspace.
class LibraryDisplayController {
  LibraryDisplayController(this._preferences);
  final LibraryDisplayStore _preferences;
  bool grid = false;
  int columns = 3;
  String? shortcut;
  bool _gridEdited = false, _columnsEdited = false, _shortcutEdited = false;

  Future<bool> restore(Set<String> allowed) async {
    final (savedGrid, savedColumns, savedShortcut) = await (
      _read(() => _preferences.readGrid()),
      _read(() => _preferences.readColumns()),
      _read(() => _preferences.readShortcut()),
    ).wait;
    final before = (grid, columns, shortcut);
    if (!_gridEdited && savedGrid != null) grid = savedGrid;
    if (!_columnsEdited && savedColumns != null) {
      columns = savedColumns.clamp(2, 4);
    }
    if (!_shortcutEdited && allowed.contains(savedShortcut)) {
      shortcut = savedShortcut;
    }
    return before != (grid, columns, shortcut);
  }

  Future<T?> _read<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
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
