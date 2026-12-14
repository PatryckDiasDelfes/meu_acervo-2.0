import 'dart:convert';

import 'epub_reader_preferences.dart';

/// Operações puras para persistir perfis nomeados de leitura.
///
/// A camada de apresentação continua responsável pelo armazenamento (Hive),
/// enquanto esta classe centraliza validação, serialização e CRUD.
class EpubReaderProfileStore {
  const EpubReaderProfileStore();

  Map<String, String> decode(Object? raw) {
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return Map<String, String>.from(decoded);
    } on FormatException {
      return const {};
    } on TypeError {
      return const {};
    }
  }

  String encode(Map<String, String> profiles) => jsonEncode(profiles);

  bool containsName(
    Map<String, String> profiles,
    String name, {
    String? excludingName,
  }) {
    final normalized = name.trim().toLowerCase();
    return profiles.keys.any(
      (existing) =>
          existing != excludingName &&
          existing.trim().toLowerCase() == normalized,
    );
  }

  Map<String, String> save(
    Map<String, String> profiles,
    String name,
    EpubReaderPreferences preferences,
  ) {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(name, 'name', 'O nome não pode ficar vazio.');
    }
    if (containsName(profiles, normalized)) {
      throw StateError('Já existe um perfil com esse nome.');
    }
    return {...profiles, normalized: preferences.encode()};
  }

  Map<String, String> rename(
    Map<String, String> profiles,
    String oldName,
    String newName,
  ) {
    final normalized = newName.trim();
    if (!profiles.containsKey(oldName)) {
      throw StateError('O perfil não existe mais.');
    }
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        newName,
        'newName',
        'O nome não pode ficar vazio.',
      );
    }
    if (containsName(profiles, normalized, excludingName: oldName)) {
      throw StateError('Já existe um perfil com esse nome.');
    }
    final updated = <String, String>{};
    for (final entry in profiles.entries) {
      updated[entry.key == oldName ? normalized : entry.key] = entry.value;
    }
    return updated;
  }

  Map<String, String> delete(Map<String, String> profiles, String name) {
    if (!profiles.containsKey(name)) return profiles;
    return Map<String, String>.from(profiles)..remove(name);
  }
}
