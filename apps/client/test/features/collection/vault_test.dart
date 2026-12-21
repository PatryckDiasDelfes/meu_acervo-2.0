import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';

import 'dart:typed_data';

void main() {
  test(
    'restaura lotes grandes e rejeita corrupção em qualquer metade',
    () async {
      final vault = LibraryVault(
        NativeDatabase.memory(),
        await AesGcm.with256bits().newSecretKey(),
      );
      addTearDown(vault.close);
      final copies = List.generate(
        1100,
        (i) => {'id': 'c$i', 'title': 'Livro $i'},
      );
      await vault.write({
        'collections': [
          {'id': 'a'},
        ],
        'copies': copies,
        'editions': [],
        'shelves': [],
        'queue': [],
      });
      final restored = await vault.read();
      expect(restored!['copies'], unorderedEquals(copies));
      await vault.customStatement(
        "UPDATE records SET payload=zeroblob(48) WHERE id='copies:c700'",
      );
      await expectLater(
        vault.read(),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
      expect(
        (await vault.read(backup: true))!['copies'],
        unorderedEquals(copies),
      );
    },
  );

  test(
    'mantém páginas de download numa gravação local e limpa ao confirmar',
    () async {
      final vault = LibraryVault(
        NativeDatabase.memory(),
        await AesGcm.with256bits().newSecretKey(),
      );
      addTearDown(vault.close);
      const scope = (collection: 'a', revision: 'r1');
      final state = <String, dynamic>{
        for (final group in LibraryVault.groups) group: <Document>[],
        'queue': <Document>[],
      };
      await vault.stagePage(scope, 0, {'items': []});
      await vault.write(state);
      expect(await vault.read(), state);
      expect(await vault.stagedPage(scope, 0), {'items': []});
      expect(
        await vault.stagedPage((collection: 'a', revision: 'r2'), 0),
        isNull,
      );
      await vault.checkpoint(discardDownloadPages: true);
      expect(await vault.stagedPage(scope, 0), isNull);
    },
  );

  test(
    'índice temporário separa acervos, ignora arquivados e troca de geração',
    () async {
      final vault = LibraryVault(
        NativeDatabase.memory(),
        await AesGcm.with256bits().newSecretKey(),
      );
      addTearDown(vault.close);
      await vault.indexCopies(List.generate(20000, (i) => i % 3 - 1));
      expect(await vault.copyOrdinals(0, 6000, 3), [18001, 18004, 18007]);
      expect(await vault.copyOrdinals(1, 0, 2), [2, 5]);
      await vault.indexCopies([1, -1, 0]);
      expect(await vault.copyOrdinals(0, 0, 50), [2]);
      expect(await vault.copyOrdinals(1, 1, 50), isEmpty);
    },
  );
  test('capas limitadas e isoladas dos backups', () async {
    final vault = LibraryVault(
      NativeDatabase.memory(),
      await AesGcm.with256bits().newSecretKey(),
    );
    addTearDown(vault.close);
    for (var i = 0; i < 33; i++) {
      await vault.storeCover('$i', Uint8List.fromList([i]));
    }
    expect(await vault.readCover('0'), [0]);
    for (var i = 0; i < 32; i++) {
      await vault.storeCover('large-$i', Uint8List(262144));
    }
    expect(await vault.readCover('0'), isNull);
    final bytes = await vault
        .customSelect('SELECT sum(length(payload)) as size FROM covers')
        .getSingle();
    expect(bytes.read<int>('size'), lessThanOrEqualTo(8388608));
    await vault.storeCover('32', Uint8List.fromList([32]));
    expect(await vault.readCover('32'), [32]);
    expect(await vault.read(), isNull);
    await vault.storeCover('32', Uint8List(262145));
    expect(await vault.readCover('32'), isNull);
    await vault.clear();
    expect(await vault.readCover('large-31'), isNull);
  });
  test('SQLite protege títulos e preserva a fila e a versão anterior', () async {
    final vault = LibraryVault(
      NativeDatabase.memory(),
      await AesGcm.with256bits().newSecretKey(),
    );
    addTearDown(vault.close);
    final state = {
      'collections': [
        {'id': 'a'},
      ],
      'copies': [
        {'id': 'c', 'title': 'Segredo'},
      ],
      'editions': [],
      'shelves': [],
      'queue': [
        {'path': 'operation'},
      ],
    };
    await vault.write(state);
    expect(await vault.read(), state);
    final before = await vault
        .customSelect(
          "SELECT hex(payload) AS value FROM records WHERE id='copies:c'",
        )
        .getSingle();
    expect(before.data['value'], isNot(contains('5365677265646F')));
    expect(await vault.hasPendingOperations(), isTrue);
    await vault.write({...state, 'queue': []});
    expect(await vault.hasPendingOperations(), isFalse);
    expect((await vault.read(backup: true))!['queue'], state['queue']);
    expect(
      (await vault
              .customSelect(
                "SELECT hex(payload) AS value FROM records WHERE id='copies:c'",
              )
              .getSingle())
          .data,
      before.data,
    );
    await vault.checkpoint();
    expect((await vault.read(backup: true))!['queue'], isEmpty);
    await vault.customStatement(
      "UPDATE records SET payload=zeroblob(48) WHERE id='queue'",
    );
    await expectLater(
      vault.read(),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    await vault.clear();
    expect(await vault.read(), isNull);
    expect(await vault.read(backup: true), isNull);
  });
}
