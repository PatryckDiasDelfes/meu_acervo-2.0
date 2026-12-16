import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';

class _Remote extends Fake implements AcervoApi {}

class _Vault extends Fake implements LibraryVault {
  @override
  Future<void> close() async {}
  @override
  Future<Document?> read({bool backup = false}) async => {
    'collections': [
      {'id': 'a'},
    ],
    'copies': List.generate(
      20000,
      (i) => <String, dynamic>{
        'id': '$i',
        'collection': 'a',
        'edition': <String, dynamic>{
          'id': 'e$i',
          'title': 'Livro $i',
          'author': i.isEven ? 'Maria' : 'João',
        },
      },
    ),
  };
}

void main() {
  test('busca paginada em 20 mil exemplares', () async {
    final library = OfflineLibrary(
      _Remote(),
      'test',
      background: true,
      vaultFactory: () async => _Vault(),
    );
    addTearDown(library.shutdown);
    await library.open();
    for (var run = 0; run < 3; run++) {
      final watch = Stopwatch()..start();
      int? offset = 0;
      var count = 0;
      while (offset != null) {
        final result = await library.request(
          'collection/acervos/a/copies',
          query: {'q': run.isOdd ? 'joão' : 'maria', 'offset': '$offset'},
        ) as Map;
        for (final item in result['items']) {
          expect(item['id'], '${count * 2 + run % 2}');
          count++;
        }
        offset = result['nextOffset'];
      }
      expect(count, 10000);
      debugPrint('200 páginas em ${watch.elapsedMilliseconds} ms');
    }
  });
}
