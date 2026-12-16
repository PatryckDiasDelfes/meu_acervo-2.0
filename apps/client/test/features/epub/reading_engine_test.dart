import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/engine/reading_engine.dart';

import 'package:meu_acervo/features/epub/engine/foliate_store.dart';
import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';

class _Sync extends Fake implements EpubPositionSync {
  Map<String, dynamic> remote = {};
  @override
  Future<void> upload(Map<dynamic, dynamic> book) async {
    remote = Map<String, dynamic>.from(book);
  }

  @override
  Future<Map<String, dynamic>> reconcile(Map<String, dynamic> local) async =>
      remote;
}

void main() {
  test('posição experimental sobrevive à reabertura e preserva anotações e sincronização', () async {
    final dir = await Directory.systemTemp.createTemp('engine');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    var box = await Hive.openBox<dynamic>('test');
    final book = <String, dynamic>{
      'id': 'a',
      'sha256': 'abc',
      'positionContentHash': 'abc',
      'cfi': 'epubcfi(/6/2)',
      'notes': ['texto'],
    };
    await box.put('a', book);
    final session = ReadingSession(book, box, 'abc', 'guest', null, null);
    expect(session.localPosition, book['cfi']);
    final sync = _Sync();
    final store = FoliateStore(box, 'a', 'abc', sync);
    await store.save('epubcfi(/6/4)', 0.3);
    expect(sync.remote['progress'], 0.3);
    final mark = {
      'index': 0,
      'value': 'epubcfi(/6/4)',
      'note': 'Teste',
      'text': 'Trecho',
    };
    await store.change({'mark': mark});
    await store.change({
      'prefs': {'dark': true, 'size': 120},
    });
    await box.close();
    box = await Hive.openBox<dynamic>('test');
    final saved = Map<String, dynamic>.from(box.get('a'));
    expect(saved, containsPair("cfi", book["cfi"]));
    expect(saved, {
      ...saved,
      ...book,
      'foliateHash': 'abc',
      'foliateCfi': 'epubcfi(/6/4)',
    });
    expect(
      ReadingSession(saved, box, 'abc', 'guest', null, null).localPosition,
      'epubcfi(/6/4)',
    );
    final replaced = ReadingSession(saved, box, 'xyz', 'guest', null, null);
    expect(replaced.localPosition, isNull);
    await expectLater(
      FoliateStore(box, 'a', 'xyz', null).save('epubcfi(/6/6)', 0.5),
      throwsStateError,
    );
    final restored = FoliateStore(box, 'a', 'abc', sync);
    expect(restored.settings['marks'], [mark]);
    expect(restored.settings['dark'], true);
    await restored.change({'remove': mark['value']});
    expect(restored.settings['marks'], isEmpty);
    await box.put('b', {...book, 'id': 'b'});
    final second = FoliateStore(box, 'b', 'abc', sync);
    expect(await second.resume(null), 'epubcfi(/6/4)');
    expect(box.get('b')['cfi'], book['cfi']);
    expect(FoliateStore.syncKey('abc'), matches(RegExp(r'^[0-9a-f]{64}$')));
  });
}
