import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'book_reading_profile_store.dart';

typedef AcervoFilter = ({
  String query,
  String? shelf,
  BookReadingStatus? status,
  bool favorites,
  int? rating,
});

class SavedAcervoFilters {
  SavedAcervoFilters(String scope, {SharedPreferencesAsync? preferences})
    : _key = 'acervo.filters:$scope',
      _preferences = preferences ?? SharedPreferencesAsync();

  final String _key;
  final SharedPreferencesAsync _preferences;

  Future<Map<String, AcervoFilter>> read() async {
    final entries = await _preferences.getStringList(_key) ?? [];
    final result = <String, AcervoFilter>{};
    for (final entry in entries) {
      final row = jsonDecode(entry) as Map<String, dynamic>;
      result[row['name'] as String] = (
        query: row['query'] as String,
        shelf: row['shelf'] as String?,
        status: BookReadingStatus.values
            .where((value) => value.name == row['status'])
            .firstOrNull,
        favorites: row['favorites'] as bool,
        rating: row['rating'] as int?,
      );
    }
    return result;
  }

  Future<void> write(Map<String, AcervoFilter> filters) =>
      _preferences.setStringList(_key, [
        for (final entry in filters.entries)
          jsonEncode({
            'name': entry.key,
            'query': entry.value.query,
            'shelf': entry.value.shelf,
            'status': entry.value.status?.name,
            'favorites': entry.value.favorites,
            'rating': entry.value.rating,
          }),
      ]);
}
