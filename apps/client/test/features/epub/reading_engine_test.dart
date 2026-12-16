import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/engine/reading_engine.dart';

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
    await session.saveLocal('epubcfi(/6/4)');
    await box.close();
    box = await Hive.openBox<dynamic>('test');
    final saved = Map<String, dynamic>.from(box.get('a'));
    expect(saved, {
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
    await expectLater(replaced.saveLocal('epubcfi(/6/6)'), throwsStateError);
  });
}
