import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

class _Remote extends Fake implements AcervoApi {}

void main() {
  test('abertura do acervo da conta com 20 mil exemplares locais', () async {
    const total = 20000;
    final directory = Directory.systemTemp.createTempSync('acervo-benchmark');
    addTearDown(() => directory.delete(recursive: true));
    final key = await AesGcm.with256bits().newSecretKey();
    final file = File('${directory.path}/library.db');
    final seed = LibraryVault(NativeDatabase(file), key);
    await seed.write({
      'collections': [
        {'id': 'a', 'name': 'Meu Acervo'},
      ],
      'copies': List.generate(
        total,
        (i) => {
          'id': 'c$i',
          'collection': 'a',
          'ordinal': 1,
          'quantity': 1,
          'edition': {
            'id': 'e$i',
            'workId': 'w$i',
            'title': 'Livro ${((i * 8191) % total).toString().padLeft(5, '0')}',
            'label': '1ª edição',
            'category': 'book',
          },
        },
      ),
      'editions': [],
      'shelves': [],
      'queue': [],
    });
    await seed.close();

    for (var run = 0; run < 6; run++) {
      final store = OfflineLibrary(
        _Remote(),
        'benchmark',
        browseByTitle: true,
        vaultFactory: () async =>
            LibraryVault(NativeDatabase.createInBackground(file), key),
      );
      store.pause();
      final controller = LibraryController(
        RestLibraryRepository(store),
        accountId: 'benchmark',
      );
      try {
        final clock = Stopwatch()..start();
        await store.open();
        final vault = clock.elapsedMicroseconds;
        await controller.initialize();
        final first = clock.elapsedMicroseconds;
        expect(controller.collection?.items.length, 50);
        expect(controller.collection?.items.first.edition.title, 'Livro 00000');
        await controller.loadCopies(append: true);
        expect(controller.collection?.items.last.edition.title, 'Livro 00099');
        // ignore: avoid_print
        print(
          'connected sample=$run vault_us=$vault first_page_us=${first - vault} total_us=$first',
        );
      } finally {
        controller.dispose();
        await store.shutdown();
      }
    }
    for (var run = 0; run < 6; run++) {
      final vault = LibraryVault(NativeDatabase.createInBackground(file), key);
      try {
        final clock = Stopwatch()..start();
        expect(await vault.hasPendingOperations(), isFalse);
        // ignore: avoid_print
        print('idle worker sample=$run queue_us=${clock.elapsedMicroseconds}');
      } finally {
        await vault.close();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
