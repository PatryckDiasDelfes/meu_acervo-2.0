import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/epub/data/epub_import.dart';

/// Biblioteca local de arquivos EPUB.
///
/// Os bytes e a posição de leitura ficam no armazenamento local do aplicativo.
/// No navegador, o Hive CE usa IndexedDB; nos dispositivos, usa armazenamento
/// persistente do aplicativo.
class EpubLibraryPage extends StatefulWidget {
  const EpubLibraryPage({super.key, required this.accountId});

  final String accountId;

  @override
  State<EpubLibraryPage> createState() => _EpubLibraryPageState();
}

class _EpubLibraryPageState extends State<EpubLibraryPage> {
  late final Future<Box<dynamic>> _boxFuture = Hive.openBox<dynamic>(
    'epub_library_${widget.accountId}',
  );
  bool _importing = false;
  String? _error;

  Future<void> _importBook() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Livro EPUB', extensions: ['epub']),
        ],
      );
      if (file == null) return;

      final name = file.name.trim();
      if (!name.toLowerCase().endsWith('.epub')) {
        throw const FormatException('Selecione um arquivo .epub.');
      }
      if (await file.length() > epubImportLimit) {
        throw const FormatException('Selecione um EPUB de até 25 MiB.');
      }
      final content = BytesBuilder(copy: false);
      await for (final chunk in file.openRead()) {
        if (content.length + chunk.length > epubImportLimit) {
          throw const FormatException('Selecione um EPUB de até 25 MiB.');
        }
        content.add(chunk);
      }
      final bytes = content.takeBytes();
      final hash = await compute(inspectEpub, bytes);

      final box = await _boxFuture;
      if (!mounted) return;
      final existing = findImportedEpub(box.values, bytes, hash);
      if (existing != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Este EPUB já está na biblioteca.'),
            action: SnackBarAction(
              label: 'Abrir',
              onPressed: () {
                if (mounted) _openBook(box, existing);
              },
            ),
          ),
        );
        return;
      }

      final id = const Uuid().v4();
      await box.put(id, <String, dynamic>{
        'id': id,
        'name': name,
        'bytes': bytes,
        'sha256': hash,
        'cfi': null,
        'progress': 0.0,
        'addedAt': DateTime.now().toIso8601String(),
      });
      if (mounted) setState(() {});
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Não foi possível importar o EPUB: $error');
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _removeBook(Box<dynamic> box, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover livro?'),
        content: const Text('O arquivo EPUB será removido deste dispositivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await box.delete(id);
    if (mounted) setState(() {});
  }

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EpubReaderPage(book: book, box: box),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Biblioteca EPUB'),
        actions: [
          IconButton(
            tooltip: 'Importar EPUB',
            onPressed: _importing ? null : _importBook,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _importing ? null : _importBook,
        icon: const Icon(Icons.file_upload_outlined),
        label: const Text('Importar EPUB'),
      ),
      body: FutureBuilder<Box<dynamic>>(
        future: _boxFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível abrir sua biblioteca: ${snapshot.error}',
                ),
              ),
            );
          }
          final box = snapshot.data!;
          final books =
              box.keys
                  .map((key) => MapEntry(key, box.get(key)))
                  .where((entry) => entry.value is Map)
                  .map((entry) => Map<String, dynamic>.from(entry.value as Map))
                  .toList()
                ..sort(
                  (a, b) => (b['addedAt'] as String? ?? '').compareTo(
                    a['addedAt'] as String? ?? '',
                  ),
                );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Text(
                'Seus livros digitais',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Os arquivos ficam salvos neste dispositivo e podem ser lidos offline.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (_importing) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                const Text('Importando arquivo…'),
              ],
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              if (books.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(Icons.auto_stories_outlined, size: 48),
                        const SizedBox(height: 12),
                        Text(
                          'Sua biblioteca está vazia',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Importe um arquivo .epub para começar a ler pelo Meu Acervo.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _importing ? null : _importBook,
                          icon: const Icon(Icons.add),
                          label: const Text('Adicionar primeiro livro'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final book in books)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.menu_book)),
                      title: Text(
                        book['name'] as String? ?? 'Livro sem título',
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: (book['progress'] as num?)?.toDouble() ?? 0,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(((book['progress'] as num?)?.toDouble() ?? 0) * 100).round()}% lido',
                          ),
                        ],
                      ),
                      isThreeLine: true,
                      onTap: () => _openBook(box, book),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'remove') {
                            _removeBook(box, book['id'] as String);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'remove',
                            child: Text('Remover'),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({super.key, required this.book, required this.box});

  final Map<String, dynamic> book;
  final Box<dynamic> box;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage> {
  late final EpubController _controller = EpubController();
  bool _failed = false;

  Future<void> _savePosition(EpubLocation location) async {
    final id = widget.book['id'] as String;
    final current = widget.box.get(id);
    if (current is! Map) return;
    await widget.box.put(id, <String, dynamic>{
      ...Map<String, dynamic>.from(current),
      'cfi': location.startCfi,
      'progress': location.progress,
    });
  }

  @override
  Widget build(BuildContext context) {
    final bytes = Uint8List.fromList(
      (widget.book['bytes'] as List).cast<int>(),
    );
    final cfi = widget.book['cfi'] as String?;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.book['name'] as String? ?? 'Leitor EPUB',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Página anterior',
            onPressed: _failed ? null : _controller.prev,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Próxima página',
            onPressed: _failed ? null : _controller.next,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      body: SafeArea(
        child: EpubViewer(
          epubController: _controller,
          epubSource: EpubSource.fromData(bytes),
          initialCfi: cfi,
          displaySettings: EpubDisplaySettings(
            flow: EpubFlow.paginated,
            snap: true,
            fontSize: 18,
            theme: EpubTheme.light(),
            allowScriptedContent: false,
          ),
          onRelocated: _savePosition,
          onLoadError: (error) {
            if (!mounted) return;
            setState(() => _failed = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível abrir este EPUB: ${error.message}',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
