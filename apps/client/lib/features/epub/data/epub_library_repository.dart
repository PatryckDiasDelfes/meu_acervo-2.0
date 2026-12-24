import 'dart:async';

import 'package:meu_acervo/core/storage/app_hive.dart';

import 'epub_checkpoint.dart';

import 'package:file_selector/file_selector.dart';

import 'dart:typed_data';

import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

import 'epub_legacy_library_migration.dart';
import 'epub_binary_store.dart';
import 'epub_import_queue.dart';
import '../domain/epub_status.dart';

typedef EpubReadingSummary = ({
  String id,
  String title,
  String? chapter,
  double progress,
  DateTime? savedAt,
});

typedef _Recency = ({dynamic key, Map book, String time});

typedef EpubStorageItem = ({
  String id,
  String title,
  int? bytes,
  bool hasLocalFile,
  bool pendingCleanup,
});

typedef EpubStorageSnapshot = ({int totalBytes, List<EpubStorageItem> items});

class EpubLibraryRepository {
  EpubLibraryRepository(
    this.accountId, {
    Future<int?> Function(String)? fileLength,
    Future<bool> Function(String)? isManagedFile,
    Future<void> Function(String)? deleteFile,
  }) : _fileLength = fileLength ?? epubBinaryLength,
       _isManagedFile = isManagedFile ?? isManagedEpubBinary,
       _deleteFile = deleteFile ?? deleteEpubBinary;

  final String accountId;
  final Future<int?> Function(String) _fileLength;
  final Future<bool> Function(String) _isManagedFile;
  final Future<void> Function(String) _deleteFile;
  static const _layoutKey = '__layout';
  static const _imports = EpubImportQueue();
  static final Set<String> _activeBooks = {};
  static final Map<String, int> _activeImports = {};
  static final Set<String> _activeRestores = {};

  String _operationKey(String id) => '$accountId:$id';

  void beginReading(String id) => _activeBooks.add(_operationKey(id));
  void endReading(String id) => _activeBooks.remove(_operationKey(id));
  void beginImport() {
    _activeImports.update(accountId, (count) => count + 1, ifAbsent: () => 1);
  }

  void endImport() {
    final count = _activeImports[accountId] ?? 0;
    if (count <= 1) {
      _activeImports.remove(accountId);
    } else {
      _activeImports[accountId] = count - 1;
    }
  }

  void beginRestore(String id) => _activeRestores.add(_operationKey(id));
  void endRestore(String id) => _activeRestores.remove(_operationKey(id));

  bool isStorageOperationBlocked(String id) =>
      _activeBooks.contains(_operationKey(id)) ||
      _activeImports.containsKey(accountId) ||
      _activeRestores.contains(_operationKey(id));
  late final queue = AppHive.openBox<dynamic>('epub_import_queue_$accountId');
  late final library = _open();
  Future<Box<dynamic>> _open() async {
    final box = await AppHive.openBox<dynamic>('epub_library_$accountId');
    if (accountId == 'offline-epub-preview') {
      await EpubLegacyLibraryMigration.migrate(box);
    }
    return box;
  }

  Stream<EpubReadingSummary?> watchReading() => Stream.multi((listener) async {
    StreamSubscription<BoxEvent>? subscription;
    var cancelled = false;
    listener.onCancel = () async {
      cancelled = true;
      await subscription?.cancel();
    };

    try {
      final box = await AppHive.openBox<dynamic>('epub_library_$accountId');
      if (cancelled) return;
      var recent = _recentReading(box);
      var summary = _summary(recent);
      subscription = box.watch().listen(
        (event) {
          // Checkpoints and display settings are not committed reading positions.
          final next = _candidate(
            event.key,
            event.deleted ? null : event.value,
          );
          final current = recent;
          if (next == null && (current == null || event.key != current.key)) {
            return;
          }
          if (current == null || event.key == current.key) {
            recent =
                current != null && (next == null || _compare(next, current) < 0)
                ? _recentReading(box)
                : next;
          } else if (next != null && _compare(next, current) > 0) {
            recent = next;
          }
          final updated = _summary(recent);
          if (updated != summary) {
            summary = updated;
            listener.add(updated);
          }
        },
        onError: listener.addError,
        onDone: listener.close,
      );
      listener.add(summary);
    } catch (error, stack) {
      if (cancelled) return;
      listener.addError(error, stack);
      listener.close();
    }
  });

  _Recency? _candidate(dynamic key, Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        epubStatus(value) != EpubReadingStatus.reading) {
      return null;
    }
    final at = _positionTime(value);
    return (
      key: key,
      book: value,
      time: (at ?? value['addedAt'])?.toString() ?? '',
    );
  }

  static int _compare(_Recency a, _Recency b) {
    final result = a.time.compareTo(b.time);
    // Resolve equal timestamps consistently across incremental updates and rescans.
    return result != 0
        ? result
        : (b.book['id'] as String).compareTo(a.book['id'] as String);
  }

  _Recency? _recentReading(Box<dynamic> box) {
    _Recency? selected;
    for (final key in box.keys) {
      final candidate = _candidate(key, box.get(key));
      if (candidate != null &&
          (selected == null || _compare(candidate, selected) > 0)) {
        selected = candidate;
      }
    }
    return selected;
  }

  Object? _positionTime(Map book) =>
      (book['foliateHash'] == book['sha256'] ? book['foliateTime'] : null) ??
      book['positionChangedAt'];

  EpubReadingSummary? _summary(_Recency? recent) {
    if (recent == null) return null;
    final book = recent.book;
    final at = _positionTime(book);
    final chapter =
        book['foliateHash'] != null && book['foliateHash'] == book['sha256']
        ? book['foliateChapter']
        : null;
    return (
      id: book['id'] as String,
      title: (book['title'] ?? book['name'] ?? 'EPUB').toString(),
      chapter: chapter is String ? chapter : null,
      progress: epubProgress(book),
      savedAt: at is String ? DateTime.tryParse(at) : null,
    );
  }

  Future<({String? id, String? error})> stage(XFile file) async =>
      _imports.stageFile(await queue, file);
  Future<void> setGrid(bool grid) async =>
      (await library).put(_layoutKey, grid ? 'grid' : 'list');
  bool isGrid(Box<dynamic> box) => box.get(_layoutKey) != 'list';
  Future<void> toggleFinished(String id) async {
    final box = await library;
    final current = box.get(id);
    if (current is! Map) return;
    await box.put(id, {
      ...current,
      'finished': epubStatus(current) != EpubReadingStatus.finished,
    });
  }

  Future<bool> patch(
    dynamic id,
    Map original,
    Map<String, dynamic> changes,
  ) async {
    final box = await library;
    final current = box.get(id);
    if (current is! Map ||
        original['sha256'] != current['sha256'] ||
        original['storagePath'] != current['storagePath']) {
      return false;
    }
    await box.put(id, {...current, ...changes});
    return true;
  }

  Future<void> remove(String id) async {
    final box = await library;
    final stored = box.get(id);
    if (stored is! Map) return;
    await box.deleteAll([id, foliateCheckpointKey(id)]);
    await _discardUnused(box, stored['storagePath']);
  }

  Future<void> _discardUnused(Box<dynamic> box, dynamic path) async {
    if (path is! String ||
        box.values.whereType<Map>().any((b) => b['storagePath'] == path) ||
        !await _isManagedFile(path)) {
      return;
    }
    try {
      await _deleteFile(path);
    } catch (_) {
      /* Remoção física pendente. */
    }
  }

  Future<EpubStorageSnapshot> storageSnapshot() async {
    final box = await library;
    final items = <EpubStorageItem>[];
    final countedPaths = <String>{};
    var totalBytes = 0;
    for (final value in box.values) {
      if (value is! Map || !isEpubRecord(value)) continue;
      final id = value['id'] as String;
      final title = (value['title'] ?? value['name'] ?? 'EPUB').toString();
      final bytes = value['bytes'];
      final path = value['storagePath'];
      final pendingPath = value['pendingDeletePath'];
      int? size;
      var hasLocalFile = false;
      var pendingCleanup = pendingPath is String;
      if (bytes is List) {
        size = bytes.length;
        hasLocalFile = true;
        totalBytes += size;
      } else {
        final activePath = path is String ? path : pendingPath;
        if (activePath is String) {
          size = await _fileLength(activePath);
          hasLocalFile = size != null;
          if (size != null && countedPaths.add(activePath)) {
            totalBytes += size;
          }
        }
      }
      items.add((
        id: id,
        title: title,
        bytes: size,
        hasLocalFile: hasLocalFile,
        pendingCleanup: pendingCleanup,
      ));
    }
    items.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return (totalBytes: totalBytes, items: items);
  }

  Future<void> removeLocalFile(String id) async {
    if (isStorageOperationBlocked(id)) {
      throw StateError(
        'Aguarde a leitura, importação ou restauração terminar.',
      );
    }
    final box = await library;
    final stored = box.get(id);
    if (stored is! Map || stored['id'] != id) {
      throw StateError('O livro não está mais disponível nesta biblioteca.');
    }
    final current = Map<String, dynamic>.from(stored);
    final pendingPath = current['pendingDeletePath'];
    if (pendingPath is String) {
      await _finishPendingDelete(box, id, pendingPath);
      return;
    }

    final bytes = current['bytes'];
    if (bytes is List) {
      current.remove('bytes');
      await box.put(id, current);
      if (current['storagePath'] is String) {
        await removeLocalFile(id);
      }
      return;
    }

    final path = current['storagePath'];
    if (path is! String) {
      throw StateError('Este livro não possui arquivo local para remover.');
    }
    if (!await _isManagedFile(path)) {
      throw StateError(
        'O arquivo não pertence ao armazenamento gerenciado do app.',
      );
    }
    final latest = box.get(id);
    if (latest is! Map ||
        latest['sha256'] != stored['sha256'] ||
        latest['storagePath'] != path) {
      throw StateError('O registro mudou durante a operação. Atualize a tela.');
    }

    final shared = box.values.whereType<Map>().any(
      (book) => book['id'] != id && book['storagePath'] == path,
    );
    final updated = Map<String, dynamic>.from(latest)..remove('storagePath');
    if (shared) {
      await box.put(id, updated);
      return;
    }

    updated['pendingDeletePath'] = path;
    await box.put(id, updated);
    await _finishPendingDelete(box, id, path);
  }

  Future<void> _finishPendingDelete(
    Box<dynamic> box,
    String id,
    String path,
  ) async {
    if (!await _isManagedFile(path)) {
      throw StateError(
        'O arquivo pendente não pertence ao armazenamento gerenciado do app.',
      );
    }
    final latest = box.get(id);
    if (latest is! Map || latest['pendingDeletePath'] != path) {
      throw StateError('O registro mudou durante a operação. Atualize a tela.');
    }
    final stillUsed = box.values.whereType<Map>().any(
      (book) => book['id'] != id && book['storagePath'] == path,
    );
    if (stillUsed) {
      final updated = Map<String, dynamic>.from(latest)
        ..remove('pendingDeletePath');
      await box.put(id, updated);
      return;
    }
    try {
      await _deleteFile(path);
      final afterDelete = box.get(id);
      if (afterDelete is Map && afterDelete['pendingDeletePath'] == path) {
        final updated = Map<String, dynamic>.from(afterDelete)
          ..remove('pendingDeletePath');
        await box.put(id, updated);
      }
    } catch (_) {
      // Mantém pendingDeletePath para que a pessoa possa tentar novamente.
      rethrow;
    }
  }

  Future<void> restore(Map<String, dynamic> book, Uint8List data) async {
    final box = await library;
    final id = book['id'] as String;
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

    await _discardUnused(box, book['storagePath']);
  }

  Future<({int imported, int duplicates, List<String> failures})> process({
    Object? onlyKey,
    required bool Function() cancelled,
    required void Function(int, int, String) progress,
    required void Function() onImport,
  }) async {
    beginImport();
    try {
      final library = await this.library;
      final queue = await this.queue;
      var imported = 0;
      var duplicates = 0;
      final failures = <String>[];
      final keys = onlyKey == null
          ? queue.keys.toList(growable: false)
          : <Object>[onlyKey];

      for (var index = 0; index < keys.length; index++) {
        if (cancelled() || !library.isOpen || !queue.isOpen) break;
        final key = keys[index];
        final raw = queue.get(key);
        if (raw is! Map) {
          await queue.delete(key);
          continue;
        }
        progress(index, keys.length, raw['name']?.toString() ?? 'EPUB');
        final item = Map<String, dynamic>.from(raw);
        final result = await _imports.importQueuedFile(library, item);
        if (result.imported) {
          imported++;
          onImport();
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
    } finally {
      endImport();
    }
  }
}
