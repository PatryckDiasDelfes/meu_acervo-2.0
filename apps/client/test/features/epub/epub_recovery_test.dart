import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/data/epub_binary_store.dart';

void main() {
  final data = Uint8List.fromList([1, 2, 3]);
  final record = {
    'id': 'book',
    'storagePath': 'old',
    'sha256': sha256.convert(data).toString(),
    'cfi': 'original',
    'notes': ['a'],
  };
  test('preferências não ocupam vagas na biblioteca', () {
    expect(isEpubRecord({'fontSize': 14}), isFalse);
    expect(isEpubRecord(record), isTrue);
    expect(isEpubRecord({'id': 'old', 'bytes': data}), isTrue);
  });
  test('arquivo diferente não substitui o livro', () async {
    await expectLater(
      restoreEpubFile(
        record,
        Uint8List(1),
        write: (_) async => fail('gravou'),
        commit: (_) async => fail('alterou'),
      ),
      throwsFormatException,
    );
  });
  test('restaura sem perder notas e posição nem duplicar bytes', () async {
    late Map saved;
    await restoreEpubFile(
      record,
      data,
      write: (_) async => 'new',
      commit: (value) async {
        saved = value;
      },
    );
    expect(saved, {...record, 'storagePath': 'new'});
  });
  test('desfaz escrita se a biblioteca falhar', () async {
    final removed = <String>[];
    await expectLater(
      restoreEpubFile(
        record,
        data,
        write: (_) async => 'new',
        commit: (_) async => throw StateError('disk'),
        discard: (path) async {
          removed.add(path);
        },
      ),
      throwsStateError,
    );
    expect(removed, ['new']);
  });
}
