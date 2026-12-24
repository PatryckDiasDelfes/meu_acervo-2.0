import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/account/domain/account_repository.dart';
import 'package:meu_acervo/features/account/presentation/controllers/account_controller.dart';

class _Account implements AccountRepository {
  final deletion = Completer<void>();
  int deletes = 0;
  AccountPreferences? saved;
  AccountPreferences current = (name: 'Leitora', automatic: true);
  int preferenceReads = 0;

  @override
  Future<AccountPreferences> preferences() async {
    preferenceReads++;
    return current;
  }

  @override
  Future<void> save(AccountPreferences preferences) async {
    saved = preferences;
    current = preferences;
  }

  @override
  Future<Uint8List> exportArchive() async => Uint8List(0);

  @override
  Future<void> delete() {
    deletes++;
    return deletion.future;
  }
}

void main() {
  test('valida nome antes de gravar preferências', () async {
    final account = _Account();
    final controller = AccountController(account);
    addTearDown(controller.dispose);
    await controller.save('  ', true);
    expect(account.saved, isNull);
    expect(controller.message, 'Informe um nome para o Social.');
    await controller.save('  Ana  ', false);
    expect(account.saved, (name: 'Ana', automatic: false));
  });

  test('confirma o nome atualizado lendo novamente as preferências', () async {
    final account = _Account();
    final controller = AccountController(account);
    addTearDown(controller.dispose);

    await controller.load();
    await controller.save('  Patryck  ', false);

    expect(account.saved, (name: 'Patryck', automatic: false));
    expect(controller.loaded, (name: 'Patryck', automatic: false));
    expect(account.preferenceReads, 2);
    expect(controller.message, 'Preferências salvas.');
  });

  test(
    'envia uma exclusão e encerra a sessão somente após confirmação',
    () async {
      final account = _Account();
      final controller = AccountController(account);
      addTearDown(controller.dispose);
      var signOuts = 0;
      Future<void> signOut() async {
        signOuts++;
      }

      final deleting = controller.delete(signOut);
      await controller.delete(signOut);
      expect(account.deletes, 1);
      expect(signOuts, 0);
      account.deletion.complete();
      await deleting;
      expect(signOuts, 1);
    },
  );
}
