import 'dart:typed_data';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_open.dart';

void main() {
  test('arquivo legado recebe hash sem copiar o binário e a recuperação verifica alterações', () async {
    final box = await Hive.openBox<dynamic>('open-test', bytes: Uint8List(0));
    addTearDown(box.close);
    final dir = await Directory.systemTemp.createTemp('epub-open');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/book.epub').writeAsBytes([1, 2, 3]);
    await box.put('book', {
      'id': 'book',
      'storagePath': file.path,
      'sha256': '',
      'progress': 0.4,
    });
    final first = (await OpenedEpub.prepare(box, 'book', stream: true))!;
    expect(first.hash, epubHash(Uint8List.fromList([1, 2, 3])));
    expect(box.get('book')['bytes'], isNull);
    expect(box.get('book')['progress'], 0.4);
    await first.close();
    final second = (await OpenedEpub.prepare(box, 'book', stream: true))!;
    expect(second.source, isNotNull);
    await file.writeAsBytes([4, 5, 6]);
    await expectLater(second.prepareFallback(), throwsFormatException);
    await second.close();
    expect(second.source, isNull);
  });
}
