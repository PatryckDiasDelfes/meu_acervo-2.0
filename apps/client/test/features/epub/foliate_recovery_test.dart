import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_checkpoint.dart';
import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';
import 'package:meu_acervo/features/epub/engine/foliate_event.dart';
import 'package:meu_acervo/features/epub/engine/foliate_store.dart';

class _RemotePosition extends Fake implements EpubPositionSync {
  @override
  Future<Map<String, dynamic>> reconcile(Map<String, dynamic> local) async => {
    'cfi': 'epubcfi(/6/8)',
    'progress': .6,
    'positionChangedAt': '2026-12-23T10:00:00Z',
  };
}

void main() {
  test('descarta ações misturadas, mensagens inválidas e voz excessiva', () {
    for (final raw in [
      '{',
      '[]',
      '{"exit":true,"ready":true}',
      '{"mark":{"value":"foo"}}',
      jsonEncode({'speak': 'x' * 3501}),
      jsonEncode({'lookup': 'x' * 8193, 'translate': true}),
    ]) {
      expect(FoliateEvent.parse(raw), isNull);
    }
    expect(FoliateEvent.parse('{"ready":true}'), isA<ActionEvent>());
    expect(
      FoliateEvent.parse('{"lookup":"livro","translate":false}'),
      isA<LookupEvent>(),
    );
  });
  test('visibilidade e posição são eventos independentes', () {
    expect(
      FoliateEvent.parse('{"cfi":"epubcfi(/6/2)","progress":0.3}'),
      isA<PositionEvent>(),
    );
    expect(
      (FoliateEvent.parse(
        '{"visible":{"section":0,"start":12,"end":18}}',
      ) as VisibilityEvent).span,
      (section: 0, start: 12, end: 18),
    );
    for (final span in [
      null,
      {'section': -1, 'start': 0, 'end': 1},
      {'section': 1, 'start': 4, 'end': 4},
    ]) {
      expect(
        (FoliateEvent.parse(
          jsonEncode({'visible': span}),
        ) as VisibilityEvent).span,
        isNull,
      );
    }
  });
  group('retomada local', () {
    late Directory dir;
    late Box<dynamic> box;
    const old = 'epubcfi(/6/2)';
    const next = 'epubcfi(/6/4)';
    const location = (cfi: next, progress: .4);
    FoliateStore store() => FoliateStore(box, 'book', 'hash', null);
    setUp(() async {
      dir = await Directory.systemTemp.createTemp();
      Hive.init(dir.path);
      box = await EpubLibraryRepository('a').library;
      await box.put('book', {
        'id': 'book',
        'sha256': 'hash',
        'title': 'Um livro',
      });
      await store().save(old, .2);
    });
    test(
      'oferece posição da conta sem substituir a local quando recusada',
      () async {
        final reader = FoliateStore(box, 'book', 'hash', _RemotePosition());
        expect(await reader.resume(old, acceptRemote: (_) async => false), old);
        expect(reader.latest['foliateCfi'], old);
        expect(
          await reader.resume(old, acceptRemote: (_) async => true),
          'epubcfi(/6/8)',
        );
        expect(reader.latest['foliateProgress'], .6);
      },
    );

    test('recupera capítulo junto com a posição após interrupção', () async {
      await store().checkpoint(location, chapter: 'Capítulo dois');
      expect(await store().resume(old), next);
      expect(store().latest['foliateChapter'], 'Capítulo dois');
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    test(
      'preferência pela posição persistida quando a tela traz um CFI antigo',
      () async {
        await store().save(next, .4);
        expect(await store().resume(old), next);
        expect(await store().resume(null), next);
      },
    );
    test('reabre após checkpoint sem chegar à gravação completa', () async {
      await store().checkpoint(location);
      expect(box.get('book')['foliateCfi'], old);
      await box.close();
      box = await EpubLibraryRepository('a').library;
      expect(await store().resume(old), next);
      expect(box.get('book')['foliateProgress'], .4);
      expect(box.get('book')['title'], 'Um livro');
      expect(box.containsKey(foliateCheckpointKey('book')), isFalse);
    });
    test('confirmação anterior não remove a última posição', () async {
      await store().checkpoint(location);
      await store().save(old, .2);
      expect(await store().resume(old), next);
    });
    test('conta e conteúdo diferentes não recebem o checkpoint', () async {
      await store().checkpoint(location);
      final other = await EpubLibraryRepository('b').library;
      expect(other.containsKey(foliateCheckpointKey('book')), isFalse);
      await box.put('book', {'sha256': 'other'});
      expect(
        await FoliateStore(box, 'book', 'other', null).resume(null),
        isNull,
      );
      await EpubLibraryRepository('a').remove('book');
      expect(box.isEmpty, isTrue);
    });
    test(
      'ignora checkpoint corrompido ou anterior à posição confirmada',
      () async {
        await box.put(foliateCheckpointKey('book'), '{');
        expect(await store().resume(old), old);
        await box.put(
          foliateCheckpointKey('book'),
          jsonEncode({
            'hash': 'hash',
            'cfi': next,
            'progress': .4,
            'at': '2000-01-01T00:00:00Z',
          }),
        );
        expect(await store().resume(old), old);
      },
    );
  });
}
