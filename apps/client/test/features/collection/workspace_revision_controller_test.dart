import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_revision_controller.dart';

void main() {
  test('reloads once for each new local revision', () async {
    var reloads = 0;
    final controller = WorkspaceRevisionController(
      initialRevision: 4,
      onRevisionChanged: () async => reloads++,
    );

    controller.handle(4);
    expect(reloads, 0);
    controller.handle(5);
    await Future<void>.delayed(Duration.zero);
    controller.handle(5);
    controller.handle(6);
    await Future<void>.delayed(Duration.zero);

    expect(reloads, 2);
    expect(controller.revision, 6);
  });
}
Formatted 1 file (0 changed) in 0.00 seconds.
