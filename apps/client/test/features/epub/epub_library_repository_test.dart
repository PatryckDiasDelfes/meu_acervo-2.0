import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';
import 'package:meu_acervo/features/epub/data/epub_checkpoint.dart';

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
      final repo = EpubLibraryRepository(
        'a',
        isManagedFile: (path) async => path == file.path,
        deleteFile: (path) async {
          await File(path).delete();
        },
      );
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

  test('Home ignora o diário e troca de livro quando a leitura mais recente sai da lista', () async {
    final library = EpubLibraryRepository('home');
    final box = await library.library;
    await box.putAll({
      'a': {'id': 'a', 'progress': .4, 'addedAt': '2026-12-02'},
      'b': {'id': 'b', 'progress': .2, 'addedAt': '2026-12-01'},
    });

    final readings = StreamIterator(library.watchReading());
    try {
      expect(await readings.moveNext(), isTrue);
      expect(readings.current?.id, 'a');

      final next = readings.moveNext();
      await box.put(foliateCheckpointKey('a'), 'mudança parcial');
      await library.setGrid(false);
      await box.put('a', {...box.get('a') as Map, 'coverRevision': 2});
      await library.toggleFinished('a');
      expect(await next, isTrue);
      expect(readings.current?.id, 'b');

      final latest = readings.moveNext();
      await box.put('c', {'id': 'c', 'progress': .8, 'addedAt': '2026-12-03'});
      expect(await latest, isTrue);
      expect(readings.current?.id, 'c');

      final previous = readings.moveNext();
      await box.delete('c');
      expect(await previous, isTrue);
      expect(readings.current?.id, 'b');
    } finally {
      await readings.cancel();
    }
  });
  test('medição e remoção local preservam metadados e progresso', () async {
    final repo = EpubLibraryRepository('storage-test');
    final box = await repo.library;
    await box.put('book', {
      'id': 'book',
      'title': 'Livro de teste',
      'name': 'Livro de teste.epub',
      'bytes': [1, 2, 3, 4, 5],
      'sha256': 'hash-original',
      'progress': .72,
      'positionChangedAt': '2026-12-23T12:00:00Z',
      'notes': ['nota'],
      'highlights': ['destaque'],
      'checkpoint': {'position': 42},
    });

    final before = await repo.storageSnapshot();
    expect(before.totalBytes, 5);
    expect(before.items.single.hasLocalFile, isTrue);

    await repo.removeLocalFile('book');
    final saved = box.get('book') as Map;
    expect(saved.containsKey('bytes'), isFalse);
    expect(saved['id'], 'book');
    expect(saved['title'], 'Livro de teste');
    expect(saved['sha256'], 'hash-original');
    expect(saved['progress'], .72);
    expect(saved['positionChangedAt'], '2026-12-23T12:00:00Z');
    expect(saved['notes'], ['nota']);
    expect(saved['highlights'], ['destaque']);
    expect(saved['checkpoint'], {'position': 42});
    final after = await repo.storageSnapshot();
    expect(after.totalBytes, 0);
    expect(after.items.single.hasLocalFile, isFalse);
  });

  test(
    'remoção local é isolada por conta e bloqueia livro em leitura',
    () async {
      final first = EpubLibraryRepository('storage-a');
      final second = EpubLibraryRepository('storage-b');
      await (await first.library).put('book', {
        'id': 'book',
        'title': 'Livro A',
        'bytes': [1, 2, 3],
      });
      await (await second.library).put('book', {
        'id': 'book',
        'title': 'Livro B',
        'bytes': [4, 5],
      });
      first.beginImport();
      await expectLater(
        first.removeLocalFile('book'),
        throwsA(isA<StateError>()),
      );
      first.endImport();
      first.beginRestore('book');
      await expectLater(
        first.removeLocalFile('book'),
        throwsA(isA<StateError>()),
      );
      first.endRestore('book');
      first.beginReading('book');
      await expectLater(
        first.removeLocalFile('book'),
        throwsA(isA<StateError>()),
      );
      first.endReading('book');
      await first.removeLocalFile('book');
      expect((await first.library).get('book')['bytes'], isNull);
      expect((await second.library).get('book')['bytes'], [4, 5]);
    },
  );

  test(
    'conta um caminho compartilhado uma única vez e preserva o outro registro',
    () async {
      final file = File('${dir.path}/managed.epub');
      await file.writeAsBytes([1, 2, 3, 4]);
      final repo = EpubLibraryRepository(
        'shared-path',
        fileLength: (path) async => File(path).length(),
        isManagedFile: (_) async => true,
        deleteFile: (path) async {
          final target = File(path);
          if (await target.exists()) await target.delete();
        },
      );
      final box = await repo.library;
      await box.putAll({
        'one': {'id': 'one', 'title': 'Um', 'storagePath': file.path},
        'two': {'id': 'two', 'title': 'Dois', 'storagePath': file.path},
      });
      expect((await repo.storageSnapshot()).totalBytes, 4);
      await repo.removeLocalFile('one');
      expect(await file.exists(), isTrue);
      expect((await box.get('two') as Map)['storagePath'], file.path);
      await repo.removeLocalFile('two');
      expect(await file.exists(), isFalse);
    },
  );

  test(
    'falha de exclusão mantém caminho recuperável para nova tentativa',
    () async {
      final file = File('${dir.path}/retry.epub');
      await file.writeAsBytes([9, 8, 7]);
      var shouldFail = true;
      final repo = EpubLibraryRepository(
        'retry-delete',
        isManagedFile: (_) async => true,
        deleteFile: (path) async {
          if (shouldFail) throw FileSystemException('simulated');
          final target = File(path);
          if (await target.exists()) await target.delete();
        },
      );
      final box = await repo.library;
      await box.put('book', {
        'id': 'book',
        'title': 'Retry',
        'storagePath': file.path,
        'sha256': 'hash',
      });
      await expectLater(
        repo.removeLocalFile('book'),
        throwsA(isA<FileSystemException>()),
      );
      final pending = box.get('book') as Map;
      expect(pending['storagePath'], isNull);
      expect(pending['pendingDeletePath'], file.path);
      expect(await file.exists(), isTrue);

      shouldFail = false;
      await repo.removeLocalFile('book');
      final cleaned = box.get('book') as Map;
      expect(cleaned.containsKey('pendingDeletePath'), isFalse);
      expect(await file.exists(), isFalse);
      expect(cleaned['sha256'], 'hash');
    },
  );

  test(
    'não remove EPUB apontado para arquivo fora do diretório gerenciado',
    () async {
      final file = File('${dir.path}/external.epub');
      await file.writeAsBytes([1, 2, 3]);
      final repo = EpubLibraryRepository(
        'external-file',
        isManagedFile: (_) async => false,
        deleteFile: (_) async => fail('Não deve apagar arquivo externo.'),
      );
      final box = await repo.library;
      await box.put('book', {
        'id': 'book',
        'title': 'Arquivo externo',
        'storagePath': file.path,
      });

      await expectLater(
        repo.removeLocalFile('book'),
        throwsA(isA<StateError>()),
      );
      expect(await file.exists(), isTrue);
      expect((box.get('book') as Map)['storagePath'], file.path);
    },
  );
}
