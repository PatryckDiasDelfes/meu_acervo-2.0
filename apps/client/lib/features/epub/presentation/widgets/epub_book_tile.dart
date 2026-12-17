import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import 'epub_book_cover.dart';
import '../../domain/epub_status.dart';

class EpubBookTile extends StatelessWidget {
  const EpubBookTile({
    super.key,
    required this.book,
    required this.grid,
    required this.open,
    required this.action,
  });
  final Map<String, dynamic> book;
  final bool grid;
  final VoidCallback open;
  final ValueChanged<String> action;
  @override
  Widget build(BuildContext context) {
    final title = _title(book);
    final status = epubStatus(book);
    final progress = status == EpubReadingStatus.finished
        ? 1.0
        : epubProgress(book);
    final menu = PopupMenuButton<String>(
      tooltip: 'Opções de $title',
      onSelected: action,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'export',
          child: Text('Exportar arquivo EPUB'),
        ),
        if (book['storagePath'] is String && book['sha256'] is String)
          const PopupMenuItem(
            value: 'restore',
            child: Text('Restaurar EPUB original'),
          ),
        const PopupMenuItem(value: 'cover', child: Text('Ajustar capa')),
        PopupMenuItem(
          value: 'read',
          child: Text(
            status == EpubReadingStatus.finished
                ? 'Desmarcar como lido'
                : 'Marcar como lido',
          ),
        ),
        const PopupMenuItem(value: 'remove', child: Text('Remover')),
      ],
    );
    final description = '${status.label} · ${(progress * 100).round()}%';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: grid
          ? InkWell(
              onTap: open,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        EpubBookCover(
                          bytes: book['cover'] as Uint8List?,
                          rotation:
                              (book['coverRotation'] as num?)?.toInt() ?? 0,
                          scale: (book['coverScale'] as num?)?.toDouble() ?? 1,
                          alignment: Alignment(
                            (book['coverX'] as num?)?.toDouble() ?? 0,
                            (book['coverY'] as num?)?.toDouble() ?? 0,
                          ),
                        ),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: Material(
                            color: Theme.of(context).colorScheme.surface,
                            shape: const CircleBorder(),
                            child: menu,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    value: progress,
                    semanticsLabel: description,
                  ),
                ],
              ),
            )
          : ListTile(
              leading: SizedBox(
                width: 40,
                height: 56,
                child: EpubBookCover(
                  bytes: book['cover'] as Uint8List?,
                  rotation: (book['coverRotation'] as num?)?.toInt() ?? 0,
                  scale: (book['coverScale'] as num?)?.toDouble() ?? 1,
                  alignment: Alignment(
                    (book['coverX'] as num?)?.toDouble() ?? 0,
                    (book['coverY'] as num?)?.toDouble() ?? 0,
                  ),
                ),
              ),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(description),
              onTap: open,
              trailing: menu,
            ),
    );
  }

  String _title(Map<String, dynamic> book) =>
      (book['title'] ?? book['name'] ?? 'Livro sem título') as String;
}
