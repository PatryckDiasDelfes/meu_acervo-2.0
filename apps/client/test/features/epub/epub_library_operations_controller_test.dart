import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/controllers/epub_library_operations_controller.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';

void main() {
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
    final queue = await repository.queue;
    final file = await File('${directory.path}/livro.epub')
        .writeAsBytes([1, 2, 3]);
    final result = await controller.importBatch(
      library,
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
