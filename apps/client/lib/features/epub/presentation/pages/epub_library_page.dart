import '../../domain/epub_status.dart';
import '../widgets/epub_book_tile.dart';
import '../dialogs/cover_adjustment.dart';
import '../../data/epub_open.dart';
import '../../data/epub_import_queue.dart';
import '../../engine/reading_engine.dart';

import 'dart:async';

import 'package:file_saver/file_saver.dart';

import 'dart:developer' as developer;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show compute, kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/epub/data/epub_import.dart';
import 'package:meu_acervo/features/epub/data/epub_binary_store.dart';
import 'package:meu_acervo/features/epub/data/epub_legacy_library_migration.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_statistics_page.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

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
  late final Future<Box<dynamic>> _importQueueFuture = Hive.openBox<dynamic>(
    'epub_import_queue_${widget.accountId}',
  );
  static const _imports = EpubImportQueue();
  static const _maxEpubBooks = EpubImportQueue.maxBooks;
  EpubReadingStatus? _filter;
  List<Map<String, dynamic>>? _cachedBooks;
  Timer? _legacyMigrationTimer;

  List<Map<String, dynamic>> _allBooks(Box<dynamic> box) {
    final cached = _cachedBooks;
    if (cached != null) return cached;

    final books =
        box.values
            .whereType<Map>()
            .where(isEpubRecord)
            .map(Map<String, dynamic>.from)
            .toList()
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
    unawaited(_resumePendingImports(box));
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
          bookBytes(book['bytes'] as List),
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
  bool _cancelImportRequested = false;
  String? _error;
  String? _importProgressLabel;
  double? _importProgress;

  Future<({int imported, int duplicates, List<String> failures})>
  _processPendingQueue(
    Box<dynamic> library,
    Box<dynamic> queue, {
    Object? onlyKey,
  }) async {
    var imported = 0;
    var duplicates = 0;
    final failures = <String>[];
    final keys = onlyKey == null
        ? queue.keys.toList(growable: false)
        : <Object>[onlyKey];

    for (var index = 0; index < keys.length; index++) {
      if (!mounted ||
          !library.isOpen ||
          !queue.isOpen ||
          _cancelImportRequested) {
        break;
      }
      final key = keys[index];
      final raw = queue.get(key);
      if (raw is! Map) {
        await queue.delete(key);
        continue;
      }
      setState(() {
        if (onlyKey == null) {
          _importProgress = keys.isEmpty ? 1 : index / keys.length;
        }
        _importProgressLabel =
            'Processando ${index + 1} de ${keys.length}: ${raw['name'] ?? 'EPUB'}';
      });

      final item = Map<String, dynamic>.from(raw);
      final result = await _imports.importQueuedFile(library, item);
      if (result.imported) {
        imported++;
        _cachedBooks = null;
        await queue.delete(key);
      } else if (result.duplicate) {
        duplicates++;
        await queue.delete(key);
      } else {
        if (result.error != null) failures.add(result.error!);
        if (!result.retryable) await queue.delete(key);
      }
    }
    return (imported: imported, duplicates: duplicates, failures: failures);
  }

  Future<void> _resumePendingImports(Box<dynamic> library) async {
    var started = false;
    try {
      final queue = await _importQueueFuture;
      if (!mounted || !queue.isOpen || queue.isEmpty || _importing) return;
      setState(() {
        _importing = true;
        _importProgress = 0;
        _importProgressLabel = 'Retomando importação interrompida…';
      });
      started = true;
      final result = await _processPendingQueue(library, queue);
      if (!mounted) return;
      setState(() {
        _cachedBooks = null;
        _error = result.failures.isEmpty
            ? null
            : result.failures.take(3).join(' ');
      });
      final count = result.imported + result.duplicates;
      if (count > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Importação retomada: ${result.imported} importado(s) · '
              '${result.duplicates} duplicado(s).',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Não foi possível retomar a fila de importação EPUB.';
        });
      }
    } finally {
      if (started && mounted) {
        setState(() {
          _importing = false;
          _importProgress = null;
          _importProgressLabel = null;
        });
      }
    }
  }

  void _cancelImport() {
    _cancelImportRequested = true;
  }

  Future<void> _importBook() async {
    if (_importing) return;
    final trace = developer.TimelineTask()..start('epub.import.batch');
    _cancelImportRequested = false;
    setState(() {
      _importing = true;
      _error = null;
      _importProgress = null;
      _importProgressLabel = 'Aguardando seleção dos arquivos…';
    });

    try {
      final files =
          await (widget.filePicker ??
              () => openFiles(
                acceptedTypeGroups: const [
                  XTypeGroup(label: 'Livros EPUB', extensions: ['epub']),
                ],
              ))();
      if (!mounted) return;

      final library = await _boxFuture;
      final queue = await _importQueueFuture;
      final failures = <String>[];
      var imported = 0;
      var duplicates = 0;

      // A biblioteca aceita no máximo 10 EPUBs no total. Duplicatas não
      // consomem vagas; cada novo livro ocupa uma vaga após ser salvo.
      final existingCount = _allBooks(library).length;
      if (existingCount >= _maxEpubBooks) {
        setState(() {
          _error =
              'Limite de $_maxEpubBooks EPUBs atingido. Remova um livro para importar outro.';
        });
        return;
      }
      for (var index = 0; index < files.length; index++) {
        if (_allBooks(library).length >= _maxEpubBooks) {
          failures.add(
            'Limite de $_maxEpubBooks EPUBs atingido; os arquivos restantes não foram importados.',
          );
          break;
        }
        if (!mounted || _cancelImportRequested) break;
        setState(() {
          _importProgress = index / files.length;
          _importProgressLabel =
              'Preparando ${index + 1} de ${files.length}: ${files[index].name}';
        });

        final staged = await _imports.stageFile(queue, files[index]);
        if (staged.error != null) {
          failures.add(staged.error!);
          continue;
        }
        final key = staged.id;
        if (key == null) continue;

        if (!mounted || _cancelImportRequested) break;
        final result = await _processPendingQueue(library, queue, onlyKey: key);
        imported += result.imported;
        duplicates += result.duplicates;
        failures.addAll(result.failures);
      }

      if (!mounted) return;
      if (_cancelImportRequested) {
        setState(() {
          _error = failures.isEmpty
              ? 'Importação pausada. Os arquivos pendentes continuam salvos para retomada.'
              : failures.take(3).join(' ');
        });
        return;
      }

      setState(() {
        _cachedBooks = null;
        _importProgress = 1;
        _importProgressLabel = null;
        _error = failures.isEmpty ? null : failures.take(3).join(' ');
      });

      final summary = [
        if (imported > 0) '$imported importado(s)',
        if (duplicates > 0) '$duplicates duplicado(s)',
        if (failures.isNotEmpty) '${failures.length} com falha/pendência',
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
      trace.finish();
      _cancelImportRequested = false;
      if (mounted) {
        setState(() {
          _importing = false;
          _importProgress = null;
          _importProgressLabel = null;
        });
      }
    }
  }

  Future<void> _transfer(
    Box<dynamic> box,
    Map<String, dynamic> book,
    bool restore,
  ) async {
    if (_openingBook || _importing) return;
    setState(() {
      _openingBook = true;
      _error = null;
    });
    try {
      final id = book['id'] as String;
      if (restore) {
        final file = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'EPUB', extensions: ['epub']),
          ],
        );
        if (file == null || !mounted) return;
        if (await file.length() > epubImportLimit) {
          throw const FormatException('EPUB acima do limite de importação.');
        }
        final data = await file.readAsBytes();
        if (data.length > epubImportLimit) {
          throw const FormatException('EPUB acima do limite de importação.');
        }
        await restoreEpubFile(
          book,
          data,
          write: (bytes) => saveEpubBinary(const Uuid().v4(), bytes),
          commit: (updated) async {
            final latest = box.get(id);
            if (latest is! Map ||
                latest['sha256'] != book['sha256'] ||
                latest['storagePath'] != book['storagePath']) {
              throw StateError('Registro alterado');
            }
            final merged = Map<String, dynamic>.from(latest)
              ..remove('bytes')
              ..remove('storagePath');
            for (final key in ['bytes', 'storagePath']) {
              if (updated.containsKey(key)) merged[key] = updated[key];
            }
            await box.put(id, merged);
          },
        );
        final oldPath = book['storagePath'];
        if (oldPath is String &&
            !box.values.whereType<Map>().any(
              (b) => b['storagePath'] == oldPath,
            )) {
          try {
            await deleteEpubBinary(oldPath);
          } catch (_) {
            /* Original already replaced. */
          }
        }
        _cachedBooks = null;
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('EPUB restaurado.')));
        }
      } else {
        final bytes = book['bytes'] is List
            ? bookBytes(book['bytes'] as List)
            : await readEpubBinary(book['storagePath'] as String);
        if (bytes == null) {
          throw const FormatException(
            'Arquivo ausente. Use Restaurar EPUB original.',
          );
        }
        if (book['sha256'] != null &&
            await compute(epubHash, bytes) != book['sha256']) {
          throw const FormatException(
            'Arquivo alterado. Use Restaurar EPUB original.',
          );
        }
        final name = 'livro-${id.replaceAll(RegExp('[^a-zA-Z0-9-]'), '')}';
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          await FileSaver.instance.saveAs(
            name: name,
            bytes: bytes,
            fileExtension: 'epub',
            mimeType: MimeType.epub,
          );
        } else {
          await FileSaver.instance.saveFile(
            name: name,
            bytes: bytes,
            fileExtension: 'epub',
            mimeType: MimeType.epub,
          );
        }
      }
    } on FormatException catch (e) {
      _error = e.message;
    } catch (_) {
      _error =
          'Não foi possível transferir o EPUB. Verifique o espaço disponível.';
    } finally {
      if (mounted) setState(() => _openingBook = false);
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
    final stored = box.get(id);
    final storagePath = stored is Map ? stored['storagePath'] as String? : null;
    await box.delete(id);
    if (storagePath != null) {
      try {
        await deleteEpubBinary(storagePath);
      } catch (_) {
        // A remoção do livro do catálogo não depende da limpeza física imediata.
      }
    }
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  bool _openingBook = false;

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    if (_openingBook) return;
    OpenedEpub? opened;
    final trace = developer.TimelineTask()..start('epub.open');
    _openingBook = true;
    if (mounted) setState(() {});
    try {
      final useFoliate =
          (kIsWeb || defaultTargetPlatform == TargetPlatform.android) &&
          widget.readerPageOverride == null &&
          widget.readerViewOverride == null;
      opened = await OpenedEpub.prepare(
        box,
        book['id'] as String,
        stream: useFoliate && !kIsWeb,
      );
      if (!mounted || opened == null) return;
      final session = ReadingSession(
        opened.book,
        box,
        opened.hash,
        widget.accountId,
        widget.readerViewOverride,
        widget.readerPageOverride,
      );
      final navigator = Navigator.of(context, rootNavigator: true);
      if (useFoliate) {
        final source = opened.source;
        final fallback = await navigator.push<bool>(
          MaterialPageRoute(
            builder: (_) => FoliateReader(source).build(session),
          ),
        );
        if (!mounted || fallback != true) return;
        await opened.prepareFallback();
        if (!mounted) return;
      }
      final page = const ClassicReader().build(session);
      await navigator.push<void>(MaterialPageRoute(builder: (_) => page));
    } on FormatException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Falha ao abrir o EPUB. Verifique o arquivo local.';
    } finally {
      try {
        await opened?.close();
      } catch (_) {
        _error = 'Falha ao fechar o arquivo.';
      }
      trace.finish();
      _openingBook = false;
      _cachedBooks = null;
      if (mounted) setState(() {});
    }
  }

  Future<void> _editCover(Box<dynamic> box, Map<String, dynamic> book) async {
    final id = book['id'] as String;
    final current = box.get(id);
    if (current is! Map) return;
    final changes = await adjustCover(context, current);
    if (changes == null || !mounted) return;
    final latest = box.get(id);
    if (latest is! Map || latest['sha256'] != current['sha256']) return;
    await box.put(id, {...latest, ...changes});
    _cachedBooks = null;
    if (mounted) setState(() {});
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
      'finished': epubStatus(current) != EpubReadingStatus.finished,
    });
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  Widget _bookTile(Box<dynamic> box, Map<String, dynamic> book, bool grid) {
    return EpubBookTile(
      key: ValueKey(book['id']),
      book: book,
      grid: grid,
      open: () => unawaited(_openBook(box, book)),
      action: (action) {
        if (action == 'export' || action == 'restore') {
          unawaited(_transfer(box, book, action == 'restore'));
        } else if (action == 'cover') {
          unawaited(_editCover(box, book));
        } else {
          unawaited(_bookAction(box, book, action == 'remove'));
        }
      },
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
                    .where((book) => epubStatus(book) == _filter)
                    .toList(growable: false);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageIntro(
                        eyebrow: 'Biblioteca digital',
                        title: 'Continue de onde parou',
                        description:
                            '${allBooks.length} de $_maxEpubBooks EPUBs',
                        icon: Icons.auto_stories_outlined,
                      ),

                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton.icon(
                            onPressed:
                                _importing || allBooks.length >= _maxEpubBooks
                                ? null
                                : _importBook,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Importar EPUBs'),
                          ),
                          if (_importing)
                            TextButton.icon(
                              onPressed: _cancelImport,
                              icon: const Icon(Icons.pause_circle_outline),
                              label: const Text('Pausar importação'),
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
                          for (final status in [
                            null,
                            ...EpubReadingStatus.values,
                          ])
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
