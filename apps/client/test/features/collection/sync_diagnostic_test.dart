import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/collection/data/local/sync_history.dart';
import 'package:meu_acervo/features/collection/data/synchronization/sync_diagnostic.dart';

void main() {
  test(
    'histórico persiste tentativa e conclusão separadamente por conta',
    () async {
      final values = <String, int>{};
      Future<int?> read(String key) async => values[key];
      Future<void> write(String key, int value) async {
        values[key] = value;
      }

      final attempted = DateTime.utc(2026, 12, 23, 12);
      final completed = attempted.subtract(const Duration(days: 2));
      SyncHistory history(String account) =>
          SyncHistory(account, readInt: read, writeInt: write);
      final accountA = history('account-a');
      await accountA.write(completed);
      await accountA.writeAttempt(attempted);

      final reopened = history('account-a');
      expect(
        (await reopened.readAttempt())?.millisecondsSinceEpoch,
        attempted.millisecondsSinceEpoch,
      );
      expect(
        (await reopened.read())?.millisecondsSinceEpoch,
        completed.millisecondsSinceEpoch,
      );
      expect(await history('account-b').readAttempt(), isNull);
      expect(await history('account-b').read(), isNull);
    },
  );

  test(
    'diagnóstico usa apenas categorias e rótulos operacionais controlados',
    () {
      final now = DateTime.utc(2026, 12, 23);
      final failure = SyncFailureDetails.fromError(
        const LibraryFailure(
          'Falha para leitor@example.com com token=secret-token em /private/books',
          statusCode: 409,
        ),
        operation: SyncOperation.updateCopy,
      );
      final text = SyncDiagnostic(
        lastAttemptAt: now,
        lastCompletedAt: now.subtract(const Duration(days: 1)),
        pending: 2,
        failure: failure,
      ).toSafeText();

      expect(text, contains('Categoria: Conflito'));
      expect(text, contains('Operação bloqueada: Atualizar exemplar'));
      expect(text, contains('Operações pendentes: 2'));
      expect(text, isNot(contains('leitor@example.com')));
      expect(text, isNot(contains('secret-token')));
      expect(text, isNot(contains('/private/books')));
      expect(text, isNot(contains('Falha para leitor')));
    },
  );

  test('falha durante atualização remota tem operação e motivo explícitos', () {
    final failure = SyncFailureDetails.fromError(
      const LibraryFailure(
        'resposta privada do servidor',
        kind: LibraryFailureKind.network,
      ),
      operation: SyncOperation.refreshServer,
      remoteRefresh: true,
    );

    expect(failure.category, SyncFailureCategory.network);
    expect(failure.operation, SyncOperation.refreshServer);
    expect(failure.reason, 'Falha ao consultar o servidor');
  });

  test('falha de persistência é classificada sem expor mensagem original', () {
    final failure = SyncFailureDetails.fromError(
      Exception('email@example.com token=private'),
      operation: SyncOperation.saveLocal,
      storageFailure: true,
    );

    expect(failure.category, SyncFailureCategory.storage);
    expect(failure.reason, 'Falha ao gravar dados no dispositivo');
  });

  test('rotas não reconhecidas não são rotuladas como movimentação', () {
    expect(
      SyncOperation.fromPath('unexpected/private/path'),
      SyncOperation.unknown,
    );
    expect(
      SyncOperation.fromPath('catalog/private/path'),
      SyncOperation.unknown,
    );
    expect(
      SyncOperation.fromPath('collection/acervos/local-id'),
      SyncOperation.createCollection,
    );
    expect(
      SyncOperation.fromPath('collection/acervos/id/batch'),
      SyncOperation.moveCopies,
    );
    expect(
      SyncOperation.fromPath('collection/acervos/id/batch-condition'),
      SyncOperation.editCopiesBatch,
    );
  });
}
