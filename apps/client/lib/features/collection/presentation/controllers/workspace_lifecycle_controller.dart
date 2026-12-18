import 'package:flutter/widgets.dart';

import '../../domain/workspace_lifecycle_store.dart';

/// Maps app lifecycle transitions to the offline store's background policy.
class WorkspaceLifecycleController {
  const WorkspaceLifecycleController(this._store);

  final WorkspaceLifecycleStore? _store;

  void handle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _store?.resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _store?.pause();
    }
  }
}
Formatted 1 file (0 changed) in 0.00 seconds.
