import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/domain/workspace_sync_store.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_sync_controller.dart';

class _Store implements WorkspaceSyncStore {
  @override
  bool canCancelMove = false;
  @override
  String? conflict = 'Conflito de localização';
  int syncCalls = 0;
  int cancelCalls = 0;

  @override
  Future<void> cancelRejectedMove() async => cancelCalls++;

  @override
  Future<void> sync() async => syncCalls++;
}

void main() {
  test('syncs normally when there is no rejected move', () async {
    final store = _Store();
    await WorkspaceSyncController(store).synchronize(
      confirmCancellation: (_) async => fail('No confirmation is expected'),
    );
    expect(store.syncCalls, 1);
    expect(store.cancelCalls, 0);
  });

  test(
    'keeps the queue unchanged when the user dismisses the prompt',
    () async {
      final store = _Store()..canCancelMove = true;
      await WorkspaceSyncController(store).synchronize(
        confirmCancellation: (conflict) async {
          expect(conflict, 'Conflito de localização');
          return null;
        },
      );
      expect(store.syncCalls, 0);
      expect(store.cancelCalls, 0);
    },
  );

  test('cancels only the rejected operation when confirmed', () async {
    final store = _Store()..canCancelMove = true;
    await WorkspaceSyncController(store)
        .synchronize(confirmCancellation: (_) async => true);
    expect(store.cancelCalls, 1);
    expect(store.syncCalls, 0);
  });

  test('retries synchronization when cancellation is declined', () async {
    final store = _Store()..canCancelMove = true;
    await WorkspaceSyncController(store)
        .synchronize(confirmCancellation: (_) async => false);
    expect(store.cancelCalls, 0);
    expect(store.syncCalls, 1);
  });
}
Formatted 1 file (1 changed) in 0.00 seconds.
