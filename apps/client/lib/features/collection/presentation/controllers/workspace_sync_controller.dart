import '../../domain/workspace_sync_store.dart';

/// Coordinates retry and rejected-move cancellation without UI dependencies.
class WorkspaceSyncController {
  const WorkspaceSyncController(this._store);

  final WorkspaceSyncStore _store;

  Future<void> synchronize({
    required Future<bool?> Function(String? conflict) confirmCancellation,
  }) async {
    if (_store.canCancelMove) {
      final cancel = await confirmCancellation(_store.conflict);
      if (cancel == null) return;
      if (cancel) {
        await _store.cancelRejectedMove();
        return;
      }
    }
    await _store.sync();
  }
}
Formatted 1 file (0 changed) in 0.00 seconds.
