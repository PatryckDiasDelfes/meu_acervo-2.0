import 'dart:async';

/// Prevents redundant reloads when the local store emits non-data notifications.
class WorkspaceRevisionController {
  WorkspaceRevisionController({
    required int initialRevision,
    required Future<void> Function() onRevisionChanged,
  }) : _revision = initialRevision,
       onRevisionChanged = onRevisionChanged;

  int _revision;
  final Future<void> Function() onRevisionChanged;

  int get revision => _revision;

  void handle(int revision) {
    if (revision == _revision) return;
    _revision = revision;
    unawaited(onRevisionChanged());
  }
}
