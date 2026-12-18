import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/guest_library/application/controllers/collector_controller.dart';
import 'package:meu_acervo/features/guest_library/application/guest_library_import_coordinator.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

void main() {
  test('gera prévia e identifica ISBNs já presentes sem gravar antes da confirmação', () async {
    final existing = GuestCopy(
      id: 'existing',
      title: 'Livro existente',
      author: 'Ana',
      location: 'Sala',
      isbn: '080442957X',
    );
    final collector = CollectorController([existing], (_) async {});
    final coordinator = GuestLibraryImportCoordinator();

    final preview = await coordinator.preview(
      filename: 'livros.csv',
      bytes: Uint8List.fromList(
        utf8.encode('Título;Autor;ISBN;Estante\nNovo;Ana;080442957X;Sala'),
      ),
      collector: collector,
    );

    expect(preview.file.books, hasLength(1));
    expect(preview.duplicateIsbns, 1);
  });

  test('confirma a importação por meio do repositório local', () async {
    final box = await Hive.openBox<String>(
      'guest_library_import_coordinator',
      bytes: Uint8List(0),
    );
    addTearDown(box.close);
    final library = GuestLibrary(() async => box);
    final coordinator = GuestLibraryImportCoordinator();
    final book = GuestCopy(
      id: 'imported',
      title: 'Livro importado',
      author: 'Ana',
      location: 'Sala',
    );

    final imported = await coordinator.import(
      library: library,
      collectionId: 'snapshot',
      books: [book],
    );

    expect(imported, 1);
    expect((await library.load()).single.id, 'imported');
  });
}
