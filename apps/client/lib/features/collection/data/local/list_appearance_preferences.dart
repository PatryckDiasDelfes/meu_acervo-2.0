import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/library_list_appearance.dart';

class ListAppearancePreferences {
  ListAppearancePreferences(
    String scope,
    String collection, {
    SharedPreferencesAsync? preferences,
  }) : _key = 'collection_list_appearance:${jsonEncode([scope, collection])}',
       _injected = preferences;

  final String _key;
  final SharedPreferencesAsync? _injected;
  late final _preferences = _injected ?? SharedPreferencesAsync();

  Future<LibraryListAppearance> read() async {
    final values = await _preferences.getStringList(_key);
    if (values == null ||
        values.isEmpty ||
        !const {'compact', 'detailed'}.contains(values.first)) {
      return const LibraryListAppearance();
    }
    return LibraryListAppearance(
      detailed: values.first == 'detailed',
      fields: {
        for (final field in LibraryListField.values)
          if (values.contains(field.name)) field,
      },
    );
  }

  Future<void> write(LibraryListAppearance appearance) =>
      _preferences.setStringList(_key, [
        appearance.detailed ? 'detailed' : 'compact',
        for (final field in appearance.fields) field.name,
      ]);
}
