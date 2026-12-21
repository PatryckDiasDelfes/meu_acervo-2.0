import 'package:sqlite3/sqlite3.dart' show SqliteException;

String? sqliteOpenFailureMessage(Object error) => switch (error) {
  SqliteException(resultCode: 5 || 6) =>
    'O cofre local está em uso. Tente novamente.',
  SqliteException(resultCode: 13) => 'Falta espaço para abrir o cofre local.',
  _ => null,
};
