import 'package:flutter/material.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_controller.dart';

/// Diálogos e folhas de gerenciamento de marcadores e anotações.
///
/// A classe recebe explicitamente engine e persistência. O BuildContext é
/// fornecido por chamada e nunca é armazenado.
class EpubReaderAnnotationDialogs {
  const EpubReaderAnnotationDialogs({
    required this.annotations,
    required this.engine,
  });

  final EpubReaderAnnotationController annotations;
  final EpubController engine;

    Future<void> showBookmarks(BuildContext context) async {
      final bookmarks = annotations.readBookmarks();
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.55,
            child: Column(
              children: [
                const ListTile(
                  title: Text(
                    'Marcadores',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: bookmarks.isEmpty
                      ? const Center(
                          child: Text('Você ainda não salvou marcadores.'),
                        )
                      : ListView.builder(
                          itemCount: bookmarks.length,
                          itemBuilder: (_, index) {
                            final item = bookmarks[index];
                            final progress =
                                ((item['progress'] as num?)?.toDouble() ?? 0)
                                    .clamp(0.0, 1.0);
                            return ListTile(
                              leading: const Icon(Icons.bookmark_outline),
                              title: Text('Posição ${(progress * 100).round()}%'),
                              subtitle: Text(item['createdAt'] as String? ?? ''),
                              onTap: () {
                                Navigator.pop(sheetContext);
                                engine.display(cfi: item['cfi'] as String);
                              },
                              trailing: IconButton(
                                tooltip: 'Excluir marcador',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await annotations.deleteBookmark(
                                    item['cfi'] as String,
                                  );
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                  await showBookmarks(context);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Future<bool> editAnnotationNote(BuildContext context, Map<String, dynamic> annotation) async {
      final controller = TextEditingController(
        text: annotation['note'] as String? ?? '',
      );
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Nota da anotação'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'Escreva uma observação sobre este trecho…',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Salvar nota'),
            ),
          ],
        ),
      );
      if (shouldSave != true) {
        controller.dispose();
        return false;
      }
  
      final cfi = annotation['cfi'];
      if (cfi is String && cfi.isNotEmpty) {
        await annotations.updateAnnotationNote(
          cfi: cfi,
          note: controller.text.trim(),
        );
        annotation['note'] = controller.text.trim();
      }
      controller.dispose();
      return true;
    }

    Future<void> showAnnotations(BuildContext context) async {
      final annotations = annotations.readAnnotations();
      final searchController = TextEditingController();
      var typeFilter = 'all';
      var sortOrder = 'recent';
  
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchController.text.trim().toLowerCase();
            final visible = annotations.where((item) {
              final type = item['type'] == 'underline'
                  ? 'underline'
                  : 'highlight';
              final matchesType = typeFilter == 'all' || type == typeFilter;
              final searchable = '${item['text'] ?? ''} ${item['note'] ?? ''}'
                  .toLowerCase();
              return matchesType && (query.isEmpty || searchable.contains(query));
            }).toList();
            visible.sort((left, right) {
              if (sortOrder == 'alphabetical') {
                return (left['text'] as String? ?? '').toLowerCase().compareTo(
                  (right['text'] as String? ?? '').toLowerCase(),
                );
              }
              final leftDate = DateTime.tryParse(
                left['createdAt'] as String? ?? '',
              );
              final rightDate = DateTime.tryParse(
                right['createdAt'] as String? ?? '',
              );
              final comparison =
                  (leftDate ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
                    rightDate ?? DateTime.fromMillisecondsSinceEpoch(0),
                  );
              return sortOrder == 'oldest' ? comparison : -comparison;
            });
  
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.78,
                child: Column(
                  children: [
                    const ListTile(
                      title: Text(
                        'Anotações e destaques',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Pesquise, filtre e organize os trechos salvos neste livro.',
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'Buscar no trecho ou na nota',
                          suffixIcon: searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpar busca',
                                  onPressed: () {
                                    searchController.clear();
                                    setSheetState(() {});
                                  },
                                  icon: const Icon(Icons.close),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) => setSheetState(() {}),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    label: const Text('Todas'),
                                    selected: typeFilter == 'all',
                                    onSelected: (_) =>
                                        setSheetState(() => typeFilter = 'all'),
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: const Text('Destaques'),
                                    selected: typeFilter == 'highlight',
                                    onSelected: (_) => setSheetState(
                                      () => typeFilter = 'highlight',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: const Text('Sublinhados'),
                                    selected: typeFilter == 'underline',
                                    onSelected: (_) => setSheetState(
                                      () => typeFilter = 'underline',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ordenar anotações',
                            initialValue: sortOrder,
                            onSelected: (value) =>
                                setSheetState(() => sortOrder = value),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'recent',
                                child: Text('Mais recentes'),
                              ),
                              PopupMenuItem(
                                value: 'oldest',
                                child: Text('Mais antigas'),
                              ),
                              PopupMenuItem(
                                value: 'alphabetical',
                                child: Text('Ordem alfabética'),
                              ),
                            ],
                            icon: const Icon(Icons.sort),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${visible.length} de ${annotations.length} anotações',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      child: annotations.isEmpty
                          ? const Center(
                              child: Text('Você ainda não salvou anotações.'),
                            )
                          : visible.isEmpty
                          ? const Center(
                              child: Text(
                                'Nenhuma anotação corresponde à busca.',
                              ),
                            )
                          : ListView.separated(
                              itemCount: visible.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final item = visible[index];
                                final cfi = item['cfi'] as String? ?? '';
                                final isUnderline = item['type'] == 'underline';
                                final selectedText =
                                    (item['text'] as String? ?? '').trim();
                                return ListTile(
                                  leading: Icon(
                                    isUnderline
                                        ? Icons.format_underlined
                                        : Icons.highlight,
                                  ),
                                  title: Text(
                                    selectedText.isEmpty
                                        ? 'Trecho sem texto salvo'
                                        : selectedText,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    [
                                          isUnderline ? 'Sublinhado' : 'Destaque',
                                          (item['note'] as String? ?? '').trim(),
                                        ]
                                        .where((value) => value.isNotEmpty)
                                        .join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: cfi.isEmpty
                                      ? null
                                      : () {
                                          Navigator.pop(sheetContext);
                                          engine.display(cfi: cfi);
                                        },
                                  trailing: Wrap(
                                    spacing: 0,
                                    children: [
                                      IconButton(
                                        tooltip: 'Editar nota',
                                        icon: const Icon(Icons.edit_note),
                                        onPressed: () async {
                                          final changed =
                                              await editAnnotationNote(context, item);
                                          if (changed && sheetContext.mounted) {
                                            setSheetState(() {});
                                          }
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'Excluir anotação',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () async {
                                          if (cfi.isNotEmpty) {
                                            await annotations
                                                .deleteAnnotation(
                                                  cfi,
                                                  underline: isUnderline,
                                                );
                                          }
                                          annotations.removeWhere(
                                            (entry) => entry['cfi'] == cfi,
                                          );
                                          if (sheetContext.mounted) {
                                            setSheetState(() {});
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      searchController.dispose();
    }
}
