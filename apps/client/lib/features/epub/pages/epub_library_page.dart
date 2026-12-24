import '../widgets/library/epub_book_shelf.dart';
import '../domain/epub_status.dart';
import '../domain/epub_library_catalog.dart';
import '../widgets/library/epub_book_tile.dart';
import '../widgets/library/cover_adjustment.dart';
import '../data/epub_open.dart';
import '../engine/reading_engine.dart';

import 'dart:async';

import '../controllers/epub_library_operations_controller.dart';

import 'dart:developer' as developer;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

import '../data/epub_library_repository.dart';

import 'package:meu_acervo/features/epub/pages/epub_library_statistics_page.dart';

import '../widgets/library/epub_library_header.dart';

class EpubLibraryPage extends StatefulWidget {
  const EpubLibraryPage({
    super.key,
    required this.accountId,
    this.offlineMode = false,
    this.readerViewOverride,
    this.readerPageOverride,
    this.filePicker,
    this.resumeId,
  });

  final String accountId;
  final bool offlineMode;
  final String? resumeId;
  final Widget? readerViewOverride;

  final Widget? readerPageOverride;
  final Future<List<XFile>> Function()? filePicker;

  @override
  State<EpubLibraryPage> createState() => _EpubLibraryPageState();
}

class _EpubLibraryPageState extends State<EpubLibraryPage> {
  late final _repository = EpubLibraryRepository(widget.accountId);
  late final _controller = EpubLibraryOperationsController(_repository);
  late final Future<Box<dynamic>> _boxFuture = _openLibrary();

  EpubReadingStatus? _filter;
  bool? _pendingGrid;
  int _layoutRevision = 0;
  Future<void> _changeLayout(bool grid) async {
    final revision = ++_layoutRevision;
    setState(() => _pendingGrid = grid);
    try {
      await _repository.setGrid(grid);
    } catch (_) {
      if (mounted && revision == _layoutRevision) {
        _error = 'Não foi possível salvar o modo de visualização.';
      }
    } finally {
      if (mounted && revision == _layoutRevision) {
        setState(() => _pendingGrid = null);
      }
    }
  }

  List<Map<String, dynamic>>? _cachedBooks;
  Timer? _legacyMigrationTimer;

  List<Map<String, dynamic>> _allBooks(Box<dynamic> box) =>
      _cachedBooks ??= _controller.books(box);

  Future<Box<dynamic>> _openLibrary() async {
    final box = await _repository.library;
    if (!mounted) return box;
    _legacyMigrationTimer?.cancel();
    _legacyMigrationTimer = Timer(
      const Duration(seconds: 2),
      () => unawaited(
        _controller.migrateLegacy(
          box,
          active: () => mounted,
          busy: () => _importing || _openingBook,
          changed: () => setState(() => _cachedBooks = null),
        ),
      ),
    );
    unawaited(_resumePendingImports());
    return box;
  }

  bool _importing = false;
  bool _cancelImportRequested = false;
  String? _error;
  String? _importProgressLabel;
  double? _importProgress;

  Future<({int imported, int duplicates, List<String> failures})>
  _processPendingQueue({Object? onlyKey}) => _repository.process(
    onlyKey: onlyKey,
    cancelled: () => !mounted || _cancelImportRequested,
    onImport: () => _cachedBooks = null,
    progress: (index, total, name) {
      setState(() {
        if (onlyKey == null) _importProgress = index / total;
        _importProgressLabel = 'Processando ${index + 1} de $total: $name';
      });
    },
  );
  Future<void> _resumePendingImports() async {
    var started = false;
    try {
      final queue = await _repository.queue;
      if (!mounted || !queue.isOpen || queue.isEmpty || _importing) return;
      setState(() {
        _importing = true;
        _importProgress = 0;
        _importProgressLabel = 'Retomando importação interrompida…';
      });
      started = true;
      final result = await _processPendingQueue();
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

      await _boxFuture;
      if (!mounted) return;
      final (:imported, :duplicates, :failures) = await _controller.importBatch(
        files,
        cancelled: () => !mounted || _cancelImportRequested,
        preparing: (index, total, name) => setState(() {
          _importProgress = index / total;
          _importProgressLabel = 'Preparando ${index + 1} de $total: $name';
        }),
        process: (key) => _processPendingQueue(onlyKey: key),
      );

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

  Future<void> _transfer(Map<String, dynamic> book, bool restore) async {
    if (_openingBook || _importing) return;
    setState(() {
      _openingBook = true;
      _error = null;
    });
    try {
      if (restore) {
        final file = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'EPUB', extensions: ['epub']),
          ],
        );
        if (file == null || !mounted) return;
        final restored = await _controller.restore(
          book,
          file,
          active: () => mounted,
        );
        if (restored && mounted) {
          _cachedBooks = null;
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('EPUB restaurado.')));
        }
      } else {
        await _controller.export(book);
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

  Future<void> _removeBook(String id) async {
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
    if (!mounted) return;
    await _repository.remove(id);
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  bool _openingBook = false;

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    if (_openingBook) return;
    OpenedEpub? opened;
    final trace = developer.TimelineTask()..start('epub.open');
    _openingBook = true;
    _repository.beginReading(book['id'] as String);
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
      _repository.endReading(book['id'] as String);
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
    await _repository.patch(id, current, changes);
    _cachedBooks = null;
    if (mounted) setState(() {});
  }

  Future<void> _bookAction(Map<String, dynamic> book, bool remove) async {
    final id = book['id'] as String;
    if (remove) return _removeBook(id);
    await _repository.toggleFinished(id);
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
          unawaited(_transfer(book, action == 'restore'));
        } else if (action == 'cover') {
          unawaited(_editCover(box, book));
        } else {
          unawaited(_bookAction(book, action == 'remove'));
        }
      },
    );
  }

  @override
  void dispose() {
    _legacyMigrationTimer?.cancel();
    super.dispose();
  }

  String? _resuming;
  void _resumeRequestedBook(Box<dynamic> box) {
    final id = widget.resumeId;
    if (id == null) {
      _resuming = null;
      return;
    }
    if (id == _resuming) return;
    _resuming = id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || widget.resumeId != id) return;
      final book = box.get(id);
      if (book is Map && book['id'] == id) {
        await _openBook(box, Map<String, dynamic>.from(book));
      }
      if (mounted &&
          widget.resumeId == id &&
          ModalRoute.of(context)?.isCurrent == true) {
        context.replace('/leitura');
      }
    });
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
          _resumeRequestedBook(box);
          final grid = _pendingGrid ?? _repository.isGrid(box);
          final allBooks = _allBooks(box);
          final books = filterEpubBooks(allBooks, _filter);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: EpubLibraryHeader(
                    count: allBooks.length,
                    importing: _importing,
                    opening: _openingBook,
                    offlineMode: widget.offlineMode,
                    grid: grid,
                    filter: _filter,
                    errorMessage: _error,
                    progress: _importProgress,
                    progressLabel: _importProgressLabel,
                    importBooks: _importBook,
                    pauseImport: () {
                      _cancelImportRequested = true;
                    },
                    openMeter: () => context.push('/paginometro'),
                    openChapters: () => context.push('/leitura/capitulos'),
                    openStatistics: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => EpubLibraryStatisticsPage(library: box),
                      ),
                    ),
                    changeLayout: _changeLayout,
                    changeFilter: (status) => setState(() => _filter = status),
                  ),
                ),
              ),
              EpubBookShelf(
                count: books.length,
                grid: grid,
                filtered: _filter != null,
                itemBuilder: (_, index) => _bookTile(box, books[index], grid),
              ),
            ],
          );
        },
      ),
    );
  }
}
