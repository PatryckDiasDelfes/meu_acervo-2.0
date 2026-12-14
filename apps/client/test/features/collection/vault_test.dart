import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';

void main() {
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
    await vault.write({...state, 'queue': []});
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
