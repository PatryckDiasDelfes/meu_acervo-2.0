/// Minimal persistence/synchronization contract required by workspace actions.
abstract interface class WorkspaceSyncStore {
  bool get canCancelMove;
  String? get conflict;
  Future<void> cancelRejectedMove();
  Future<void> sync();
}
