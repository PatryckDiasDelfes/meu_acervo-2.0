import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

import 'catalog_panel.dart';

Future<void> showWorkspaceCatalogDialog({
  required BuildContext context,
  required LibraryController library,
  required TextEditingController query,
  required ValueNotifier<bool> busy,
  required VoidCallback manual,
  required Future<void> Function(LibraryController, String) lookup,
  required ValueChanged<Edition> cover,
  required ValueChanged<Edition> correct,
  required ValueChanged<Edition> register,
  required ValueChanged<Edition> publish,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Adicionar livro'),
          leading: IconButton(
            tooltip: 'Fechar catálogo',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(dialogContext),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: CatalogPanel(
                  library: library,
                  query: query,
                  busy: busy,
                  manual: manual,
                  lookup: lookup,
                  cover: cover,
                  correct: correct,
                  register: register,
                  publish: publish,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
Formatted 1 file (0 changed) in 0.00 seconds.
