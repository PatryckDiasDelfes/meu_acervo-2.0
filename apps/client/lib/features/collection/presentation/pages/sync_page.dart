import '../widgets/sync_timestamp.dart';
import '../controllers/workspace_sync_controller.dart';
import '../widgets/rejected_move_dialog.dart';
import '../../../../core/errors/library_failure.dart';
import '../../data/synchronization/revision_merge.dart';
import 'recovery_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../data/offline_library.dart';

class SyncPage extends StatelessWidget {
  const SyncPage(this.store, {super.key, this.onCoverResolved});
  final void Function(String editionId, String copyId)? onCoverResolved;
  final OfflineLibrary store;
  Future<void> _reviewCover(BuildContext context, OfflineLibrary store) async {
    final choice = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Conflito de capa pessoal'),
        content: const Text(
          'A capa mudou em outro aparelho. Escolha qual alteração manter.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Revisar depois'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Manter a da conta'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Aplicar minha alteração'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    try {
      final target = store.coverConflictTarget;
      await store.resolveCoverConflict(keepLocal: choice);
      if (target != null && context.mounted) {
        onCoverResolved?.call(target.editionId, target.copyId);
      }
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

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

  Future<void> _sync(BuildContext context) async {
    try {
      await WorkspaceSyncController(store).synchronize(
        confirmCancellation: (conflict) =>
            confirmRejectedMove(context, conflict),
      );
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
        final last = store.lastSyncedAt;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length + 1,
          itemBuilder: (context, i) {
            if (i > 0) {
              return ListTile(
                leading: Icon(
                  i == 1 && store.syncError != null
                      ? Icons.error_outline
                      : Icons.cloud_upload_outlined,
                ),
                title: Text(items[i - 1]),
                subtitle: Text(
                  i == 1 && store.syncError != null
                      ? 'Envio interrompido · ${store.syncError}'
                      : 'Salvo neste aparelho · aguardando envio',
                ),
              );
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
                      : store.conflict != null || store.syncError != null
                      ? 'Sincronização precisa de atenção'
                      : store.offline
                      ? 'Aguardando conexão'
                      : store.pending > 0
                      ? 'Aguardando envio'
                      : last == null
                      ? 'Aguardando conexão'
                      : 'Acervo atualizado',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SyncTimestamp(last, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  'Última tentativa · ${_formatSyncDate(context, store.lastAttemptAt)}',
                  textAlign: TextAlign.center,
                ),
                Text(
                  'Operações pendentes · ${store.pending}',
                  textAlign: TextAlign.center,
                ),
                if (store.syncBlockedOperation != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Operação interrompida: ${store.syncBlockedOperation}',
                          ),
                          const SizedBox(height: 4),
                          Text('Motivo: ${store.syncBlockedReason}'),
                          if (store.syncFailureCategory != null)
                            Text(
                              'Categoria: ${store.syncFailureCategory!.label}',
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (store.syncError != null && items.isEmpty)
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
                if (store.hasCoverConflict)
                  OutlinedButton(
                    onPressed: () => _reviewCover(context, store),
                    child: const Text('Revisar conflito de capa'),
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
                  onPressed: store.syncing ? null : () => _sync(context),
                  icon: const Icon(Icons.sync),
                  label: Text(
                    store.syncError != null || store.offline
                        ? 'Tentar novamente'
                        : 'Sincronizar agora',
                  ),
                ),
                TextButton.icon(
                  onPressed: store.syncing
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: store.syncDiagnostic.toSafeText(),
                            ),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Diagnóstico copiado com segurança.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copiar diagnóstico'),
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

String _formatSyncDate(BuildContext context, DateTime? value) {
  if (value == null) return 'Não registrada';
  final local = value.toLocal();
  final date = MaterialLocalizations.of(context).formatShortDate(local);
  final time = TimeOfDay.fromDateTime(local).format(context);
  return '$date, $time';
}
