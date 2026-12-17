import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/collector.dart';

void main() {
  test('Medição local', () async {
    final db = LibraryVault(
      NativeDatabase.memory(),
      await AesGcm.with256bits().newSecretKey(),
    );
    addTearDown(db.close);
    for (final n in [5000, 10000, 50000, 100000]) {
      final books = List.generate(
        n,
        (i) => GuestCopy(
          id: '$i',
          title: 'Título $i',
          author: 'Autor $i',
          location: 'Sala',
        ),
      );
      final c = Collector(books, (_) async {});
      final data = {
        'copies': books.map((b) => b.toJson()).toList(),
        'collections': [
          {'id': 'a'},
        ],
        'editions': [],
        'shelves': [],
        'queue': [],
      };
      final watch = Stopwatch()..start();
      expect(c.matches('título ${n - 1}', 'Todos').length, 1);
      final search = watch.elapsedMilliseconds;
      watch.reset();
      await db.write(data);
      final load = watch.elapsedMilliseconds;
      watch.reset();
      await db.patch({
        'queue': [
          {'operation': 'test$n'},
        ],
      });
      final delta = watch.elapsedMicroseconds;
      watch.reset();
      expect((await db.read())!['copies'].length, n);
      debugPrint(
        'n=$n busca=$search ms importação incremental=$load ms gravação isolada=$delta µs abertura=${watch.elapsedMilliseconds} ms',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
