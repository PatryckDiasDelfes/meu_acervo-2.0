import 'epub_reader_sheet_header.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

/// Apresentação de sumário, busca no livro e notas de rodapé.
class EpubReaderNavigationDialogs {
  const EpubReaderNavigationDialogs._();

  static Future<void> showFootnote({
    required BuildContext context,
    required EpubFootnote note,
    required bool isWeb,
    required ValueChanged<String> onWebMessage,
  }) async {
    final content = note.text.trim();
    if (isWeb) {
      onWebMessage(
        content.isEmpty ? 'Nota de rodapé sem texto extraído.' : content,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nota de rodapé',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  content.isEmpty
                      ? 'Esta nota não possui texto extraído.'
                      : content,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> showContents({
    required BuildContext context,
    required List<EpubChapter> chapters,
    required ValueChanged<String> onChapterSelected,
    required ValueChanged<String> onMessage,
  }) async {
    if (chapters.isEmpty) {
      onMessage('O sumário ainda não foi carregado.');
      return;
    }

    Widget chapterTile(BuildContext sheet, EpubChapter chapter, int depth) =>
        Padding(
          padding: EdgeInsets.only(left: depth.clamp(0, 5) * 12.0),
          child: Column(
            children: [
              ListTile(
                dense: true,
                leading: Icon(
                  depth == 0
                      ? Icons.article_outlined
                      : Icons.subdirectory_arrow_right,
                  size: 20,
                ),
                title: Text(
                  chapter.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.pop(sheet);
                  onChapterSelected(chapter.href);
                },
              ),
              for (final child in chapter.subitems)
                chapterTile(sheet, child, depth + 1),
            ],
          ),
        );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.68,
          child: Column(
            children: [
              const EpubReaderSheetHeader(
                title: 'Sumário',
                icon: Icons.format_list_bulleted,
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  itemCount: chapters.length,
                  itemBuilder: (_, index) =>
                      chapterTile(sheetContext, chapters[index], 0),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> searchBook({
    required BuildContext context,
    required Future<List<EpubSearchResult>> Function(String query) search,
    required ValueChanged<String> onResultSelected,
  }) async {
    final queryController = TextEditingController();
    List<EpubSearchResult> results = [];
    var searching = false;
    String? error;

    Future<void> runSearch(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final query = queryController.text.trim();
      if (!dialogContext.mounted || query.isEmpty || searching) return;
      setDialogState(() {
        searching = true;
        error = null;
      });
      try {
        final found = await search(query).timeout(const Duration(seconds: 20));
        if (!dialogContext.mounted) return;
        setDialogState(() => results = found);
      } catch (_) {
        if (dialogContext.mounted) {
          setDialogState(
            () => error = 'A busca demorou demais ou não pôde ser concluída.',
          );
        }
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => searching = false);
        }
      }
    }

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Buscar no livro'),
            scrollable: true,
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: queryController,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Digite uma palavra ou frase',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: searching
                            ? null
                            : () => runSearch(dialogContext, setDialogState),
                      ),
                    ),
                    onSubmitted: (_) =>
                        runSearch(dialogContext, setDialogState),
                  ),
                  if (searching)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (!searching && results.isNotEmpty)
                    SizedBox(
                      height: 280,
                      child: ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (_, index) => ListTile(
                          title: Text(
                            results[index].excerpt,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            Navigator.pop(dialogContext);
                            onResultSelected(results[index].cfi);
                          },
                        ),
                      ),
                    ),
                  if (!searching &&
                      results.isEmpty &&
                      error == null &&
                      queryController.text.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Nenhuma ocorrência encontrada.'),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Fechar'),
              ),
            ],
          ),
        ),
      );
    } finally {
      queryController.dispose();
    }
  }
}
