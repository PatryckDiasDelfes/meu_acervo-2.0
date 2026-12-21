import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/book_cover_resolver.dart';
import '../../data/isbn.dart';
import 'manual_cover_actions.dart';

class CoverOptions extends StatelessWidget {
  const CoverOptions({
    super.key,
    required this.isbn,
    required this.select,
    this.selectManual,
    this.title = '',
    this.author = '',
    this.publisher = '',
    this.maxBytes = 2000000,
  });
  final String isbn;
  final ValueChanged<Uint8List> select;
  final ValueChanged<Uint8List>? selectManual;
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
        final result = await showDialog<({Uint8List bytes, bool manual})>(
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
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Nenhuma capa correspondente foi encontrada.'),
                      ManualCoverActions(
                        maxBytes: maxBytes,
                        select: (bytes) =>
                            Navigator.pop(dialog, (bytes: bytes, manual: true)),
                      ),
                    ],
                  );
                }
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in items)
                      TextButton(
                        onPressed: () => Navigator.pop(dialog, (
                          bytes: item.bytes,
                          manual: false,
                        )),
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
        if (context.mounted && result != null) {
          final save = result.manual ? selectManual ?? select : select;
          save(result.bytes);
        }
      },
    );
  }
}
