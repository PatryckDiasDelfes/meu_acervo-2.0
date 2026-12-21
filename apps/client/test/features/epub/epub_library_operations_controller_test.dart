import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/controllers/epub_library_operations_controller.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';

void main() {
  test('recusa lote acima de 10 antes de preparar os arquivos', () async {
    final controller = EpubLibraryOperationsController(
      EpubLibraryRepository('oversized-batch'),
    );
    final result = await controller.importBatch(
      List.generate(11, (index) => XFile('livro-$index.epub')),
      cancelled: () => false,
      preparing: (_, _, _) => fail('O lote inválido não pode ser preparado'),
      process: (_) async => fail('O lote inválido não pode ser processado'),
    );
    expect(result.imported, 0);
    expect(result.failures.single, contains('até 10 EPUBs'));
  });

  test('pausa após gravar arquivo mantém o EPUB para retomada', () async {
    final directory = await Directory.systemTemp.createTemp('epub-batch');
    Hive.init(directory.path);
    addTearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });
    final repository = EpubLibraryRepository('batch');
    final controller = EpubLibraryOperationsController(repository);
    final library = await repository.library;
    for (var i = 0; i < 12; i++) {
      await library.put(i, {
        'id': 'book-$i',
        'bytes': [0],
      });
    }
    final queue = await repository.queue;
    final file = await File('${directory.path}/livro.epub')
        .writeAsBytes([1, 2, 3]);
    final result = await controller.importBatch(
      [XFile(file.path)],
      cancelled: () => queue.isNotEmpty,
      preparing: (_, _, _) {},
      process: (_) async => fail('Arquivo pausado não pode ser processado'),
    );
    expect(result.imported, 0);
    expect(result.failures, isEmpty);
    expect(queue.length, 1);
  });
}
