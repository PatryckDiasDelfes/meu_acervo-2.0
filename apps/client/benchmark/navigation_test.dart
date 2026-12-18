import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';

void main() {
  test('retorno à aba com 20 mil livros', () {
    final c = BookListController(
      GuestLibrary(() async => throw UnimplementedError()),
    );
    c.copies = List.generate(
      20000,
      (i) => GuestCopy(
        id: '$i',
        title: 'Livro ${(i * 73) % 20000}',
        author: 'Autor',
        location: '',
      ),
    );
    final sw = Stopwatch()..start();
    expect(c.groups.length, 20000);
    final first = sw.elapsedMilliseconds;
    sw.reset();
    for (int i = 0; i < 10; i++) {
      expect(c.groups.length, 20000);
    }
    debugPrint('primeiro $first ms, 10 retornos ${sw.elapsedMicroseconds} us');
    sw.reset();
    for (final term in [
      'livro 1',
      'livro 12',
      'livro 123',
      'livro 1234',
      'livro 12345',
    ]) {
      c.filter = term;
      expect(c.groups.isNotEmpty, true);
    }
    debugPrint('5 buscas ${sw.elapsedMicroseconds} us');
  });
}
