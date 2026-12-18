import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/book_cover_resolver.dart';
import '../../data/isbn.dart';

class CoverOptions extends StatelessWidget {
  const CoverOptions({
    super.key,
    required this.isbn,
    required this.select,
    this.title = '',
    this.author = '',
    this.publisher = '',
    this.maxBytes = 2000000,
  });
  final String isbn;
  final ValueChanged<Uint8List> select;
  final int maxBytes;
  final String title, author, publisher;
  @override
  Widget build(BuildContext context) {
    final code = isbn13(isbn);
    if (code == null && title.trim().length < 3) return const SizedBox.shrink();
    return TextButton.icon(
      icon: const Icon(Icons.collections_outlined),
      label: const Text('Buscar capas por ISBN, título e autor'),
      onPressed: () async {
        final options = BookCoverResolver.shared.options(
          isbn,
          title: title,
          author: author,
          publisher: publisher,
        );
        final result = await showDialog<Uint8List>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Escolha uma capa'),
            scrollable: true,
            content: FutureBuilder<List<CoverOption>>(
              future: options,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                final items =
                    snapshot.data
                        ?.where((item) => item.bytes.length <= maxBytes)
                        .toList() ??
                    [];
                if (items.isEmpty) {
                  return const Text(
                    'Nenhuma capa correspondente foi encontrada. Confira os dados bibliográficos, a conexão ou escolha uma foto.',
                  );
                }
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in items)
                      TextButton(
                        onPressed: () => Navigator.pop(dialog, item.bytes),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.memory(
                              item.bytes,
                              width: 106,
                              height: 158,
                              cacheWidth: 320,
                              fit: BoxFit.contain,
                            ),
                            Text(item.source),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        );
        if (context.mounted && result != null) select(result);
      },
    );
  }
}
Formatted 1 file (1 changed) in 0.01 seconds.
