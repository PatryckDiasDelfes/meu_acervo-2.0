import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

enum BookReadingStatus {
  unread('Não lido'),
  reading('Em leitura'),
  finished('Lido');

  const BookReadingStatus(this.label);
  final String label;
}

typedef BookReadingState = ({
  BookReadingStatus status,
  bool favorite,
  int rating,
});

BookReadingState readBookReadingState(List<String>? values) {
  if (values == null || values.length != 3) {
    return (status: BookReadingStatus.unread, favorite: false, rating: 0);
  }
  return (
    status: BookReadingStatus.values.firstWhere(
      (status) => status.name == values[0],
      orElse: () => BookReadingStatus.unread,
    ),
    favorite: values[1] == 'true',
    rating: (int.tryParse(values[2]) ?? 0).clamp(0, 5),
  );
}

class BookReadingProfileStore {
  BookReadingProfileStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'book_reading_profile:';
  static final _changes = StreamController<String>.broadcast();
  static Stream<String> get changes => _changes.stream;

  final SharedPreferencesAsync _preferences;

  Future<List<String>?> load(String id) =>
      _preferences.getStringList('$_key$id');

  Future<Map<String, BookReadingState>> readScope(String scope) async {
    final prefix = '$_key$scope';
    final keys = (await _preferences.getKeys())
        .where((key) => key.startsWith(prefix))
        .toSet();
    if (keys.isEmpty) return {};
    final entries = await _preferences.getAll(allowList: keys);
    return {
      for (final entry in entries.entries)
        if (entry.value case final List values)
          entry.key.substring(prefix.length): readBookReadingState(
            values.whereType<String>().toList(),
          ),
    };
  }

  Future<void> save(String id, List<String> values) async {
    await _preferences.setStringList('$_key$id', values);
    _changes.add(id);
  }
}
