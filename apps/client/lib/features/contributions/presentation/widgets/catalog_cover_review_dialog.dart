import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class CatalogCoverReviewDialog extends StatelessWidget {
  const CatalogCoverReviewDialog({
    super.key,
    required this.title,
    required this.edition,
    required this.publisher,
    required this.isbn,
    required this.own,
    required this.preview,
  });

  final String title;
  final String? edition, publisher, isbn;
  final bool own;
  final Future<Object?> preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metadata = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value) in [
          ('Edição', edition),
          ('Editora', publisher),
          ('ISBN', isbn),
        ])
          if (value != null && value.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(
                  text: '$label\n',
                  style: theme.textTheme.labelMedium,
                  children: [
                    TextSpan(text: value, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
        Text(
          own
              ? 'Outra pessoa moderadora precisa revisar esta contribuição.'
              : 'Confira se a imagem corresponde a esta edição.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    return FutureBuilder<Object?>(
      future: preview,
      builder: (context, snapshot) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: SizedBox(
          width: 540,
          child: MediaQuery.sizeOf(context).width >= 550
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _previewImage(context, snapshot)),
                    const SizedBox(width: 20),
                    Expanded(child: metadata),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _previewImage(context, snapshot),
                    const SizedBox(height: 16),
                    metadata,
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
          TextButton(
            onPressed: own ? null : () => Navigator.pop(context, 'rejected'),
            child: const Text('Recusar'),
          ),
          FilledButton(
            onPressed: own || snapshot.data is! Uint8List
                ? null
                : () => Navigator.pop(context, 'approved'),
            child: const Text('Aprovar e publicar'),
          ),
        ],
      ),
    );
  }

  Widget _previewImage(BuildContext context, AsyncSnapshot<Object?> snapshot) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: SizedBox(
            height: 244,
            width: double.infinity,
            child: switch (snapshot.data) {
              final Uint8List bytes => InteractiveViewer(
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  semanticLabel: 'Capa para revisão',
                  errorBuilder: (_, _, _) => const Center(
                    child: Text('Não foi possível exibir a imagem.'),
                  ),
                ),
              ),
              _ when snapshot.hasError => const Center(
                child: Text('Não foi possível abrir a capa.'),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ),
      );
}
