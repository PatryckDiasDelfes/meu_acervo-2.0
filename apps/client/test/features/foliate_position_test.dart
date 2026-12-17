import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/engine/foliate_position.dart';

void main() {
  test('valida localização e ignora progresso inválido', () {
    expect(
      parsePosition({'cfi': 'epubcfi(/2)', 'progress': double.nan}),
      isNull,
    );
    expect(parsePosition({'cfi': 'url', 'progress': 0}), isNull);
    expect(parsePosition({'cfi': 'epubcfi(/2)', 'progress': 2})?.progress, 1);
  });
  test('repete escrita após erro sem perder a localização', () async {
    final calls = <String>[];
    var errors = 0;
    final p = FoliatePosition(
      (cfi, f) async {
        calls.add(cfi);
        if (calls.length == 1) throw StateError('falha');
      },
      () {
        errors++;
      },
    );
    p.schedule((cfi: 'a', progress: 0.1));
    await p.flush();
    await p.flush();
    await p.flush();
    expect(calls, ['a', 'a']);
    expect(errors, 1);
  });
  test(
    'saída aguarda gravação pendente e salva somente a posição mais recente',
    () async {
      final gate = Completer<void>();
      final calls = <String>[];
      final p = FoliatePosition((cfi, f) async {
        calls.add(cfi);
        await gate.future;
      }, () => fail('erro inesperado'));
      p.schedule((cfi: 'a', progress: 0.1));
      final first = p.flush();
      p.schedule((cfi: 'b', progress: 0.2));
      p.schedule((cfi: 'c', progress: 0.3));
      final last = p.flush();
      expect(calls, ['a']);
      gate.complete();
      await Future.wait([first, last]);
      expect(calls, ['a', 'c']);
    },
  );
}
