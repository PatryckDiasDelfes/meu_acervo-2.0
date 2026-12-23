abstract interface class LibraryDisplayStore {
  Future<bool?> readGrid();
  Future<int?> readColumns();
  Future<String?> readShortcut();
  Future<bool?> readDescending();
  Future<String?> readCollection();
  Future<void> writeDescending(bool value);
  Future<void> writeCollection(String value);
  Future<void> writeGrid(bool value);
  Future<void> writeColumns(int value);
  Future<void> writeShortcut(String value);
}
