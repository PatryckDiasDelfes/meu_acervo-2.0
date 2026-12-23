import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/workspace_sync_action.dart';

class _StatusStore extends OfflineLibrary {
  _StatusStore()
    : super(
        AcervoApi(
          'https://api.example.test',
          MockClient((_) async => throw StateError('A checagem é visual.')),
          () => null,
        ),
        'teste',
      );
  @override
  int pending = 0;
  @override
  DateTime? lastRefresh = DateTime(2026, 12, 23, 13, 45);
  void refresh() => notifyListeners();
}

void main() {
  testWidgets('exibe a última sincronização e permite repetir quando há erro', (
    tester,
  ) async {
    final store = _StatusStore();
    addTearDown(store.dispose);
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceSyncNotice(
            store: store,
            open: () {},
            retry: () => attempts++,
          ),
        ),
      ),
    );
    expect(find.text('Acervo atualizado'), findsOneWidget);
    expect(find.textContaining('Última sincronização'), findsOneWidget);
    expect(find.text('0 alterações pendentes'), findsOneWidget);

    store.pending = 2;
    store.syncError = 'Falha ao enviar';
    store.refresh();
    await tester.pump();
    expect(find.text('Sincronização precisa de atenção'), findsOneWidget);
    expect(find.text('2 alterações pendentes'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    expect(attempts, 1);
  });
}
