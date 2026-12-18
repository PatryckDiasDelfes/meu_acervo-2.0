/// Minimal persistence/synchronization contract required by workspace actions.
abstract interface class WorkspaceSyncStore {
  bool get canCancelMove;
  String? get conflict;
  Future<void> cancelRejectedMove();
  Future<void> sync();
}
Formatted 1 file (0 changed) in 0.00 seconds.
