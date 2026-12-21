import 'package:shared_preferences/shared_preferences.dart';

class BookReadingProfileStore {
  BookReadingProfileStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  Future<List<String>?> load(String id) =>
      _preferences.getStringList('book_reading_profile:$id');

  Future<void> save(String id, List<String> values) =>
      _preferences.setStringList('book_reading_profile:$id', values);
}
