import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/epub/data/epub_import.dart';
import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/data/epub_legacy_library_migration.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_statistics_page.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_reader_page.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_book_cover.dart';

/// Biblioteca local de arquivos EPUB.
///
/// Os bytes e a posição de leitura ficam no armazenamento local do aplicativo.
/// No navegador, o Hive CE usa IndexedDB; nos dispositivos, usa armazenamento
/// persistente do aplicativo.
class EpubLibraryPage extends StatefulWidget {
  const EpubLibraryPage({
    super.key,
    required this.accountId,
    this.offlineMode = false,
    this.readerViewOverride,
    this.readerPageOverride,
    this.filePicker,
  });

  final String accountId;
  final bool offlineMode;
  final Widget? readerViewOverride;

  /// Substitui a página de leitura em testes de navegação da biblioteca.
  final Widget? readerPageOverride;
  final Future<List<XFile>> Function()? filePicker;

  @override
  State<EpubLibraryPage> createState() => _EpubLibraryPageState();
}

class _EpubLibraryPageState extends State<EpubLibraryPage> {
  static const _layoutKey = '__layout';
  late final Future<Box<dynamic>> _boxFuture = _openLibrary();
  _ReadingStatus? _filter;
  List<Map<String, dynamic>>? _cachedBooks;
  Timer? _legacyMigrationTimer;

  List<Map<String, dynamic>> _allBooks(Box<dynamic> box) {
    final cached = _cachedBooks;
    if (cached != null) return cached;

    final books =
        box.values.whereType<Map>().map(Map<String, dynamic>.from).toList()
          ..sort(
            (a, b) => (b['addedAt'] as String? ?? '').compareTo(
              a['addedAt'] as String? ?? '',
            ),
          );
    _cachedBooks = books;
    return books;
  }

  Future<Box<dynamic>> _openLibrary() async {
    final box = await Hive.openBox<dynamic>('epub_library_${widget.accountId}');
    if (widget.accountId == 'offline-epub-preview') {
      await EpubLegacyLibraryMigration.migrate(box);
    }
    // Migrações antigas não competem com o primeiro acesso à biblioteca.
    _legacyMigrationTimer?.cancel();
    _legacyMigrationTimer = Timer(
      const Duration(seconds: 2),
      () => unawaited(_loadOlderBookCovers(box)),
    );
    return box;
  }

  Future<void> _loadOlderBookCovers(Box<dynamic> box) async {
    var updated = false;
    for (final key in box.keys.toList()) {
      while (mounted && (_importing || _openingBook)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!mounted || !box.isOpen) return;
      final book = box.get(key);
      if (book is! Map ||
          book['metadataLoaded'] == true ||
          book['bytes'] is! List) {
        continue;
      }

      EpubDetails? details;
      try {
        details = await compute(
          inspectEpubBook,
          _bookBytes(book['bytes'] as List),
        );
      } on FormatException {
        // Keep the original record when an older EPUB cannot be inspected.
      } catch (_) {
        continue;
      }
      if (!mounted || !box.isOpen) return;
      final current = box.get(key);
      if (current is! Map) continue;
      try {
        await box.put(key, {
          ...current,
          'title': ?details?.title,
          'cover': ?details?.cover,
          'sha256': ?details?.hash,
          'metadataLoaded': true,
        });
      } catch (_) {
        continue;
      }
      updated = true;
      // Entrega tempo de CPU e I/O à navegação/leitura entre registros legados.
      await Future<void>.delayed(const Duration(milliseconds: 35));
    }
    if (updated && mounted) {
      _cachedBooks = null;
      setState(() {});
    }
  }

  bool _importing = false;
  String? _error;
  String? _importProgressLabel;
  double? _importProgress;

  Future<({bool imported, bool duplicate, String? error})> _importSingleFile(
    Box<dynamic> box,
    XFile file,
  ) async {
    final name = file.name.trim();
    if (!name.toLowerCase().endsWith('.epub')) {
      return (
        imported: false,
        duplicate: false,
        error: '$name: extensão inválida.',
      );
    }

    try {
      if (await file.length() > epubImportLimit) {
        return (
          imported: false,
          duplicate: false,
          error: '$name: excede 25 MiB.',
        );
      }
      final content = BytesBuilder(copy: false);
      await for (final chunk in file.openRead()) {
        if (content.length + chunk.length > epubImportLimit) {
          return (
            imported: false,
            duplicate: false,
            error: '$name: excede 25 MiB.',
          );
        }
        content.add(chunk);
      }
      final bytes = content.takeBytes();
      if (bytes.isEmpty) {
        return (
          imported: false,
          duplicate: false,
          error: '$name: arquivo vazio.',
        );
      }

      // ZIP/XML e SHA-256 são processados fora da thread de interface.
      final details = await compute(inspectEpubBook, bytes);
      final existing = findImportedEpub(box.values, bytes, details.hash);
      if (existing != null) {
        return (imported: false, duplicate: true, error: null);
      }

      final id = const Uuid().v4();
      await box.put(id, <String, dynamic>{
        'id': id,
        'name': name,
        'bytes': bytes,
        'sha256': details.hash,
        'metadataLoaded': true,
        'title': details.title,
        'cover': details.cover,
        'cfi': null,
        'progress': 0.0,
        'addedAt': DateTime.now().toIso8601String(),
      });
      return (imported: true, duplicate: false, error: null);
    } on FormatException catch (error) {
      return (
        imported: false,
        duplicate: false,
        error: '$name: ${error.message}',
      );
    } catch (_) {
      return (
        imported: false,
        duplicate: false,
        error: '$name: não foi possível ler ou salvar o arquivo.',
      );
    }
  }

  Future<void> _importBook() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _error = null;
      _importProgress = null;
      _importProgressLabel = 'Aguardando seleção dos arquivos…';
    });

    try {
      // openFiles permite selecionar vários EPUBs na mesma janela.
      final files =
          await (widget.filePicker ??
              () => openFiles(
                acceptedTypeGroups: const [
                  XTypeGroup(label: 'Livros EPUB', extensions: ['epub']),
                ],
              ))();
      if (files.isEmpty || !mounted) return;

      final box = await _boxFuture;
      var imported = 0;
      var duplicates = 0;
      final failures = <String>[];

      for (var index = 0; index < files.length; index++) {
        if (!mounted || !box.isOpen) break;
        setState(() {
          _importProgress = index / files.length;
          _importProgressLabel =
              'Importando ${index + 1} de ${files.length}: ${files[index].name}';
        });

        // Um arquivo por vez limita o pico de memória; cada put é durável
        // antes de iniciar o próximo item do lote.
        final result = await _importSingleFile(box, files[index]);
        if (result.imported) {
          imported++;
          _cachedBooks = null;
        } else if (result.duplicate) {
          duplicates++;
        } else if (result.error != null) {
          failures.add(result.error!);
        }
      }

      if (!mounted) return;
      setState(() {
        _cachedBooks = null;
        _importProgress = 1;
        _importProgressLabel = null;
        _error = failures.isEmpty
            ? null
            : 'Falha em ${failures.length} arquivo(s): ${failures.take(3).join(' ')}';
      });

      final summary = [
        if (imported > 0) '$imported importado(s)',
        if (duplicates > 0) '$duplicates duplicado(s)',
        if (failures.isNotEmpty) '${failures.length} com falha',
      ].join(' · ');
      if (summary.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(summary)));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Não foi possível abrir ou acessar os arquivos selecionados.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _importing = false;
          _importProgress = null;
          _importProgressLabel = null;
        });
      }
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
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  bool _openingBook = false;

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    if (_openingBook) return;
    _openingBook = true;
    if (mounted) setState(() {});
    try {
      final id = book['id'] as String;
      final saved = box.get(id);
      if (saved is! Map) return;
      var current = Map<String, dynamic>.from(saved);
      EpubPositionSync? sync;

      // Old records may not have a content hash. Calculate it off the UI
      // isolate for both guest and account libraries, then persist it once.
      var hash = (current['sha256'] as String?)?.trim();
      if (hash == null || hash.isEmpty) {
        hash = await compute<Uint8List, String>(
          _epubHash,
          _bookBytes(current['bytes'] as List),
        );
        current = {...current, 'sha256': hash};
        try {
          await box.put(id, current);
        } catch (_) {
          // A falta de espaço não deve impedir a leitura deste EPUB.
        }
      }

      try {
        final client = Supabase.instance.client;
        if (client.auth.currentUser?.id == widget.accountId) {
          sync = EpubPositionSync(client, widget.accountId, hash);
        }
      } catch (_) {
        // Local reading never depends on the cloud session or connectivity.
      }
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              widget.readerPageOverride ??
              EpubReaderPage(
                book: current,
                box: box,
                positionSync: sync,
                readerViewOverride: widget.readerViewOverride,
              ),
        ),
      );
    } finally {
      _openingBook = false;
      _cachedBooks = null;
      if (mounted) setState(() {});
    }
  }

  Future<void> _bookAction(
    Box<dynamic> box,
    Map<String, dynamic> book,
    bool remove,
  ) async {
    final id = book['id'] as String;
    if (remove) return _removeBook(box, id);
    final current = box.get(id);
    if (current is! Map) return;
    await box.put(id, {
      ...current,
      'finished': _status(current) != _ReadingStatus.finished,
    });
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  Widget _bookTile(Box<dynamic> box, Map<String, dynamic> book, bool grid) {
    final title = _title(book);
    final status = _status(book);
    final progress = status == _ReadingStatus.finished ? 1.0 : _progress(book);
    final menu = PopupMenuButton<bool>(
      tooltip: 'Opções de $title',
      onSelected: (remove) => _bookAction(box, book, remove),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: false,
          child: Text(
            status == _ReadingStatus.finished
                ? 'Desmarcar como lido'
                : 'Marcar como lido',
          ),
        ),
        const PopupMenuItem(value: true, child: Text('Remover')),
      ],
    );
    final description = '${status.label} · ${(progress * 100).round()}%';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: grid
          ? InkWell(
              onTap: () => unawaited(_openBook(box, book)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        EpubBookCover(bytes: book['cover'] as Uint8List?),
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
                child: EpubBookCover(bytes: book['cover'] as Uint8List?),
              ),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(description),
              onTap: () => unawaited(_openBook(box, book)),
              trailing: menu,
            ),
    );
  }

  @override
  void dispose() {
    _legacyMigrationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leitura')),
      body: FutureBuilder<Box<dynamic>>(
        future: _boxFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Não foi possível abrir a biblioteca neste dispositivo.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final box = snapshot.data!;
          final grid = box.get(_layoutKey) != 'list';
          final allBooks = _allBooks(box);
          final books = _filter == null
              ? allBooks
              : allBooks
                    .where((book) => _status(book) == _filter)
                    .toList(growable: false);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PageIntro(
                        eyebrow: 'Biblioteca digital',
                        title: 'Continue de onde parou',
                        description: 'Seus arquivos EPUB, progresso e preferências de leitura reunidos em um só lugar.',
                        icon: Icons.auto_stories_outlined,
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton.icon(
                            onPressed: _importing ? null : _importBook,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Importar EPUBs'),
                          ),
                          if (!widget.offlineMode)
                            OutlinedButton.icon(
                              onPressed: () => context.push('/paginometro'),
                              icon: const Icon(Icons.speed_outlined),
                              label: const Text('Paginômetro'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    EpubLibraryStatisticsPage(library: box),
                              ),
                            ),
                            icon: const Icon(Icons.insights_outlined),
                            label: const Text('Estatísticas'),
                          ),
                          if (!widget.offlineMode)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/leitura/capitulos'),
                              icon: const Icon(Icons.format_list_numbered),
                              label: const Text('Capítulos e volumes'),
                            ),
                        ],
                      ),
                      if (_importing) ...[
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: _importProgress,
                          semanticsLabel: 'Importando vários arquivos EPUB',
                        ),
                        if (_importProgressLabel != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _importProgressLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                      if (_openingBook) ...[
                        const SizedBox(height: 8),
                        const LinearProgressIndicator(
                          semanticsLabel: 'Preparando abertura do EPUB',
                        ),
                      ],
                      if (_error case final error?) ...[
                        const SizedBox(height: 8),
                        Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        selected: {grid},
                        segments: const [
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.grid_view),
                            label: Text('Grade'),
                          ),
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.view_list),
                            label: Text('Lista'),
                          ),
                        ],
                        onSelectionChanged: (selection) async {
                          await box.put(
                            _layoutKey,
                            selection.single ? 'grid' : 'list',
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final status in [null, ..._ReadingStatus.values])
                            ChoiceChip(
                              label: Text(status?.filterLabel ?? 'Todos'),
                              selected: _filter == status,
                              onSelected: (_) =>
                                  setState(() => _filter = status),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: books.isEmpty
                    ? SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            _filter == null
                                ? 'Importe um EPUB para começar sua biblioteca digital.'
                                : 'Nenhum livro neste filtro.',
                          ),
                        ),
                      )
                    : grid
                    ? SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 180,
                              mainAxisExtent: 208,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], true),
                      )
                    : SliverList.builder(
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], false),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _ReadingStatus {
  unread('A ler', 'A ler'),
  reading('Lendo', 'Lendo'),
  finished('Lido', 'Lidos');

  const _ReadingStatus(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

double _progress(Map book) =>
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

_ReadingStatus _status(Map book) {
  final progress = _progress(book);
  if (book['finished'] == true || (book['finished'] == null && progress == 1)) {
    return _ReadingStatus.finished;
  }
  if (progress > 0 || (book['cfi'] as String?)?.isNotEmpty == true) {
    return _ReadingStatus.reading;
  }
  return _ReadingStatus.unread;
}

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;

Uint8List _bookBytes(List bytes) =>
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

String _epubHash(Uint8List bytes) => sha256.convert(bytes).toString();
