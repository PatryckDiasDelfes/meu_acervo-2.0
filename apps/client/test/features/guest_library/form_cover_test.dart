import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/form_cover.dart';

void main() {
  test('troca de edição descarta alternativa e ignora busca atrasada', () {
    final cover = FormCover('080442957X');
    final bytes = Uint8List(5);
    cover.choose(bytes, photo: false);
    expect(cover.update('9780804429573'), false);
    expect(cover.selection, same(bytes));
    expect(cover.update('9788535914849'), true);
    expect(cover.selection, isNull);
    expect(cover.suggest('080442957X', bytes), false);
    expect(cover.preview, isNull);
    expect(cover.suggest('9788535914849', bytes), true);
    expect(cover.selection, isNull);
    cover.update('');
    expect(cover.preview, isNull);
  });
  test('foto pessoal prevalece sobre a busca mesmo após editar o código', () {
    final cover = FormCover('');
    final bytes = Uint8List(5);
    cover.choose(bytes, photo: true);
    cover.update('9788535914849');
    expect(cover.suggest('9788535914849', Uint8List(3)), false);
    expect(cover.selection, same(bytes));
  });
}
