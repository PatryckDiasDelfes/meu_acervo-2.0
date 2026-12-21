import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';

void main() {
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp();
    Hive.init(dir.path);
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });
  test('contas não compartilham livros, fila ou visualização', () async {
    final a = EpubLibraryRepository('a'), b = EpubLibraryRepository('b');
    await (await a.library).put('id', {'title': 'A'});
    await (await a.queue).put('item', {'name': 'arquivo'});
    await a.setGrid(false);
    expect(await b.library, isEmpty);
    expect(await b.queue, isEmpty);
    expect(b.isGrid(await b.library), isTrue);
    expect(a.isGrid(await a.library), isFalse);
  });
  test('edição preserva progresso e não recria registro removido', () async {
    final repo = EpubLibraryRepository('a');
    final box = await repo.library;
    final original = {'sha256': 'hash'};
    await box.put('id', {...original, 'progress': .6});
    expect(await repo.patch('id', original, {'title': 'A'}), isTrue);
    expect(box.get('id')['progress'], .6);
    await box.put('id', {'sha256': 'novo'});
    expect(await repo.patch('id', original, {'title': 'B'}), isFalse);
    await repo.remove('id');
    expect(await repo.patch('id', original, {'title': 'B'}), isFalse);
    expect(box.get('id'), isNull);
  });
  test(
    'arquivo compartilhado só é apagado depois do último registro',
    () async {
      final file = await File('${dir.path}/teste.epub').create();
      final repo = EpubLibraryRepository('a');
      final box = await repo.library;
      for (final id in ['1', '2']) {
        await box.put(id, {'storagePath': file.path});
      }
      await repo.remove('1');
      expect(await file.exists(), isTrue);
      await repo.remove('2');
      expect(await file.exists(), isFalse);
    },
  );
}
