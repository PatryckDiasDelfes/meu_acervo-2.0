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
                ? 'Sem conexão · Tentar novamente'
                : db.pending > 0
                ? 'Salvo no aparelho · ${db.pending} pendente(s) · Sincronizar'
                : 'Sincronizar acervo'),
        onPressed: db.syncing ? null : onPressed,
        icon: Badge(
          isLabelVisible: db.pending > 0 || db.conflict != null,
          label: Text(db.conflict != null ? '!' : '${db.pending}'),
          child: Icon(db.offline ? Icons.cloud_off : Icons.sync),
        ),
      );
    },
  );
}
Formatted 1 file (1 changed) in 0.00 seconds.
