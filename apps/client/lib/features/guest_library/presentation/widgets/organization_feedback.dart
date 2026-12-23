import 'package:material_ui/material_ui.dart';

import '../controllers/organizer.dart';

void showOrganizationUndo(
  BuildContext context,
  OrganizationResult result, {
  required Future<void> Function() refresh,
  bool retry = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        retry
            ? 'Não foi possível desfazer. Confira se os exemplares mudaram.'
            : result.tagged
            ? 'Etiqueta aplicada.'
            : 'Exemplares movidos.',
      ),
      action: SnackBarAction(
        label: retry ? 'Tentar novamente' : 'Desfazer',
        onPressed: () async {
          try {
            await result.undo();
          } catch (_) {
            if (!context.mounted) return;
            await refresh();
            if (context.mounted) {
              showOrganizationUndo(
                context,
                result,
                refresh: refresh,
                retry: true,
              );
            }
            return;
          }
          if (context.mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  result.tagged
                      ? 'Etiquetas anteriores restauradas.'
                      : 'Exemplares devolvidos à origem.',
                ),
              ),
            );
            await refresh();
          }
        },
      ),
    ),
  );
}
