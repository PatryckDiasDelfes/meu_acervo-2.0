import 'sync_timestamp.dart';

import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/collection/data/offline_library.dart';

class WorkspaceSyncAction extends StatelessWidget {
  const WorkspaceSyncAction({
    super.key,
    required this.store,
    required this.onPressed,
  });

  final OfflineLibrary store;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (_, _) {
      final db = store;
      return IconButton(
        tooltip:
            db.conflict ??
            (db.syncing
                ? 'Sincronizando…'
                : db.offline
                ? 'Sem conexão · Ver sincronização'
                : db.pending > 0
                ? 'Salvo no aparelho · ${db.pending} pendente(s) · Ver sincronização'
                : 'Status da sincronização'),
        onPressed: onPressed,
        icon: Badge(
          isLabelVisible: db.pending > 0 || db.conflict != null,
          label: Text(db.conflict != null ? '!' : '${db.pending}'),
          child: Icon(db.offline ? Icons.cloud_off : Icons.sync),
        ),
      );
    },
  );
}

class WorkspaceSyncNotice extends StatelessWidget {
  const WorkspaceSyncNotice({
    super.key,
    required this.store,
    required this.open,
    required this.retry,
  });

  final OfflineLibrary store;
  final VoidCallback open, retry;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final pending = store.pending;
      final needsAttention = store.conflict != null || store.syncError != null;
      if (pending == 0 &&
          !needsAttention &&
          !store.offline &&
          !store.syncing &&
          store.lastSyncedAt == null) {
        return const SizedBox.shrink();
      }

      final theme = Theme.of(context);
      return Card(
        color: theme.colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    needsAttention
                        ? Icons.info_outline
                        : store.offline
                        ? Icons.cloud_off_outlined
                        : pending > 0
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_done_outlined,
                  ),
                  title: Text(switch ((
                    needsAttention,
                    store.syncing,
                    pending,
                  )) {
                    (true, _, _) => 'Sincronização precisa de atenção',
                    (_, true, _) => 'Sincronizando acervo',
                    (_, _, > 0) => 'Alterações salvas neste aparelho',
                    _ =>
                      store.offline
                          ? 'Aguardando conexão'
                          : store.lastSyncedAt == null
                          ? 'Sincronização do acervo'
                          : 'Acervo atualizado',
                  }),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pending == 1
                            ? '1 alteração pendente'
                            : '$pending alterações pendentes',
                      ),
                      SyncTimestamp(store.lastSyncedAt),
                    ],
                  ),
                ),
              ),
              if (store.syncing) const LinearProgressIndicator(),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: open,
                    child: const Text('Ver sincronização'),
                  ),
                  if (!store.syncing &&
                      (pending > 0 || needsAttention || store.offline))
                    TextButton(
                      onPressed: retry,
                      child: const Text('Tentar novamente'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
