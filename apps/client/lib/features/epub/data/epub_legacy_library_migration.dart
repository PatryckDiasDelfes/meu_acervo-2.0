import 'package:hive_ce/hive.dart';

/// Migra os EPUBs importados por versões antigas do modo visitante.
///
/// A caixa legada nunca é apagada. O destino atual sempre vence em colisões,
/// e um marcador torna a operação idempotente sem adicionar registros falsos
/// à lista de livros.
class EpubLegacyLibraryMigration {
  EpubLegacyLibraryMigration._();

  static const String legacyBoxName = 'epub_library_guest';
  static const String completionKey = '__migration:guest-epub:v1';

  static Future<void> migrate(Box<dynamic> destination) async {
    if (destination.get(completionKey) == true) return;

    final legacy = Hive.isBoxOpen(legacyBoxName)
        ? Hive.box<dynamic>(legacyBoxName)
        : await Hive.openBox<dynamic>(legacyBoxName);

    final missingRecords = <dynamic, dynamic>{};
    for (final key in legacy.keys) {
      if (!destination.containsKey(key)) {
        missingRecords[key] = legacy.get(key);
      }
    }

    if (missingRecords.isNotEmpty) {
      await destination.putAll(missingRecords);
    }

    // Write the marker only after every copied record has been persisted.
    await destination.put(completionKey, true);
  }
}
