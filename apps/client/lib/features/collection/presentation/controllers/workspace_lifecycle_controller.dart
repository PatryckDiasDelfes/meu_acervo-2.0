import 'package:flutter/widgets.dart';

import '../../domain/workspace_lifecycle_store.dart';

/// Maps app lifecycle transitions to the offline store's background policy.
class WorkspaceLifecycleController {
  WorkspaceLifecycleController(this._store);

  final WorkspaceLifecycleStore? _store;

  bool _paused = false;

  void handle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _paused) {
      _paused = false;
      _store?.resume();
    } else if (!_paused &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      _paused = true;
      _store?.pause();
    }
  }
}
