import '../../../../core/errors/library_failure.dart';
import '../../data/synchronization/revision_merge.dart';
import 'recovery_page.dart';

import 'package:material_ui/material_ui.dart';

import '../../data/offline_library.dart';

class SyncPage extends StatelessWidget {
  const SyncPage(this.store, {super.key});
  final OfflineLibrary store;
  Future<void> _reviewFields(
    BuildContext context,
    RevisionConflict review,
  ) async {
    final choices = <String, bool>{};
    final fields = review.fields;
    String label(dynamic value) => value is bool
        ? (value ? 'Na lixeira' : 'No acervo')
        : value == ''
        ? 'Sem valor'
        : value.toString();
    final apply = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(review.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Escolha qual valor manter em cada campo. As demais alterações serão combinadas.',
                ),
                for (final field in fields) ...[
                  const SizedBox(height: 16),
                  Text(
                    revisionFields[field]!,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  for (final local in [true, false])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(local ? 'Neste aparelho' : 'No servidor'),
                      subtitle: Text(
                        label((local ? review.local : review.remote)[field]),
                      ),
                      selected: choices[field] == local,
                      leading: Icon(
                        choices[field] == local
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      onTap: () => refresh(() => choices[field] = local),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Depois'),
            ),
            FilledButton(
              onPressed: choices.length == fields.length
                  ? () => Navigator.pop(dialog, true)
                  : null,
              child: const Text('Aplicar e sincronizar'),
            ),
          ],
        ),
      ),
    );
    if (apply != true || !context.mounted) return;
    try {
      await store.resolveRevision(review, choices);
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sincronização')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.actions;
        final recoveries = store.pendingRegistrationRecoveries;
        final pendingCovers = store.pendingCoverUploads;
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
                  store.syncing
                      ? Icons.sync
                      : store.offline
                      ? Icons.cloud_off
                      : store.pending > 0 || last == null
                      ? Icons.cloud_upload_outlined
                      : Icons.cloud_done_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                Text(
                  store.syncing
                      ? 'Sincronizando…'
                      : store.offline
                      ? 'Sincronização interrompida'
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
                if (store.syncError != null)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        store.syncError!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                if (store.review case final review?)
                  OutlinedButton(
                    onPressed: () => _reviewFields(context, review),
                    child: const Text('Revisar diferenças'),
                  ),
                if (store.retrySeconds != null)
                  Text(
                    'Nova tentativa automática após ${store.retrySeconds} segundos.',
                    textAlign: TextAlign.center,
                  ),
                if (store.syncing && store.downloaded > 0)
                  Text('Exemplares conferidos: ${store.downloaded}'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: store.syncing ? null : store.sync,
                  icon: const Icon(Icons.sync),
                  label: const Text('Sincronizar agora'),
                ),
                if (store.syncing)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Sincronizando acervo',
                  ),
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
                if (recoveries.isNotEmpty) ...[
                  Text(
                    'Cadastros aguardando recuperação',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final recovery in recoveries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.library_add_check_outlined),
                      title: Text(
                        'Cadastro ${recovery.registrationId.length > 8 ? recovery.registrationId.substring(0, 8) : recovery.registrationId}',
                      ),
                      subtitle: Text(
                        'Acervo ${recovery.collectionId} • ${recovery.copyCount} exemplar(es) • '
                        '${recovery.registrationPending ? 'cadastro aguardando confirmação' : 'cadastro confirmado'} • '
                        '${recovery.pendingInventoryCopyCount} exemplar(es) com inventário pendente',
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Essas operações já estão salvas neste aparelho. A sincronização retoma pela fila existente; não refaça o cadastro.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (pendingCovers > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Capas aguardando envio: $pendingCovers',
                    ),
                  ),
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
