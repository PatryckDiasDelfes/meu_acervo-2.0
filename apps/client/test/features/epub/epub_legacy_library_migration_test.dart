import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_legacy_library_migration.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-legacy-migration-');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('migra somente chaves ausentes e preserva a caixa legada', () async {
    final legacy = await Hive.openBox<dynamic>(
      EpubLegacyLibraryMigration.legacyBoxName,
    );
    await legacy.put('legacy-book', {
      'id': 'legacy-book',
      'name': 'Livro visitante legado',
      'progress': 0.42,
    });
    await legacy.put('shared-key', {
      'id': 'shared-key',
      'name': 'Registro antigo',
      'progress': 0.1,
    });

    final destination = await Hive.openBox<dynamic>(
      'epub_library_offline-epub-preview',
    );
    await destination.put('shared-key', {
      'id': 'shared-key',
      'name': 'Registro atual',
      'progress': 0.8,
    });

    await EpubLegacyLibraryMigration.migrate(destination);

    expect(destination.get('legacy-book')['name'], 'Livro visitante legado');
    expect(destination.get('shared-key')['name'], 'Registro atual');
    expect(destination.get(EpubLegacyLibraryMigration.completionKey), isTrue);
    expect(legacy.get('legacy-book'), isNotNull);
    expect(legacy.get('shared-key')['name'], 'Registro antigo');

    await destination.put('legacy-book', {
      'id': 'legacy-book',
      'name': 'Livro atualizado',
      'progress': 0.9,
    });
    await EpubLegacyLibraryMigration.migrate(destination);
    expect(destination.get('legacy-book')['name'], 'Livro atualizado');
  });
}
