import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/domain/workspace_lifecycle_store.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_lifecycle_controller.dart';

class _Store implements WorkspaceLifecycleStore {
  int pauses = 0;
  int resumes = 0;

  @override
  void pause() => pauses++;

  @override
  void resume() => resumes++;
}

void main() {
  test('pauses and resumes background synchronization with app lifecycle', () {
    final store = _Store();
    final controller = WorkspaceLifecycleController(store);

    controller.handle(AppLifecycleState.paused);
    controller.handle(AppLifecycleState.hidden);
    controller.handle(AppLifecycleState.resumed);

    controller.handle(AppLifecycleState.resumed);
    expect(store.pauses, 1);
    expect(store.resumes, 1);
  });

  test('does nothing when no offline store is attached', () {
    final controller = WorkspaceLifecycleController(null);
    expect(() => controller.handle(AppLifecycleState.resumed), returnsNormally);
  });
}
