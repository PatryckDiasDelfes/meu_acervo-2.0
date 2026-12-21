import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/account/domain/account_repository.dart';
import 'package:meu_acervo/features/account/presentation/controllers/account_controller.dart';

class _Account implements AccountRepository {
  final deletion = Completer<void>();
  int deletes = 0;
  AccountPreferences? saved;

  @override
  Future<AccountPreferences> preferences() async =>
      (name: 'Leitora', automatic: true);

  @override
  Future<void> save(AccountPreferences preferences) async =>
      saved = preferences;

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
