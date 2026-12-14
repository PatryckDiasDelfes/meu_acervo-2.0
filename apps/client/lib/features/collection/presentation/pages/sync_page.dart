import 'recovery_page.dart';

import 'package:material_ui/material_ui.dart';

import '../../data/offline_library.dart';

class SyncPage extends StatelessWidget {
  const SyncPage(this.store, {super.key});
  final OfflineLibrary store;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sincronização')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.actions;
        final last = store.lastRefresh;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length + 1,
          itemBuilder: (context, i) {
            if (i > 0) {
              return ListTile(leading: Text('$i'), title: Text(items[i - 1]));
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  store.offline ? Icons.cloud_off : Icons.cloud_done_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                Text(
                  store.syncing
                      ? 'Sincronizando…'
                      : store.offline
                      ? 'Envio interrompido'
                      : store.pending > 0
                      ? 'Salvo no aparelho'
                      : last == null
                      ? 'Aguardando conexão'
                      : 'Acervo atualizado',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (last != null)
                  Text(
                    'Última atualização nesta sessão • ${TimeOfDay.fromDateTime(last).format(context)}',
                    textAlign: TextAlign.center,
                  ),
                if (store.syncError != null) Text(store.syncError!),
                if (store.syncing && store.downloaded > 0)
                  Text('Exemplares conferidos: ${store.downloaded}'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: store.syncing ? null : store.sync,
                  icon: const Icon(Icons.sync),
                  label: const Text('Sincronizar agora'),
                ),
                if (store.syncing) const LinearProgressIndicator(),
                TextButton(
                  onPressed: store.syncing
                      ? null
                      : () async {
                          try {
                            final rows = await store.backupBooks();
                            if (context.mounted) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RecoveryPage(rows),
                                ),
                              );
                            }
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Cópia indisponível.'),
                                ),
                              );
                            }
                          }
                        },
                  child: const Text('Consultar cópia de recuperação'),
                ),
                const SizedBox(height: 24),
                Text(
                  'Alterações pendentes (${items.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  items.isEmpty ? 'Nenhum envio pendente.' : 'Os dados estão neste aparelho. Evite desinstalar ou limpar o app antes de concluir os envios.',
                ),
              ],
            );
          },
        );
      },
    ),
  );
}
