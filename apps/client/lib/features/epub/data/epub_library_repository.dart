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

class EpubLibraryRepository {
  EpubLibraryRepository(this.accountId);
  final String accountId;
  static const _layoutKey = '__layout';
  static const _imports = EpubImportQueue();
  late final queue = AppHive.openBox<dynamic>('epub_import_queue_$accountId');
  late final library = _open();
  Future<Box<dynamic>> _open() async {
    final box = await AppHive.openBox<dynamic>('epub_library_$accountId');
    if (accountId == 'offline-epub-preview') {
      await EpubLegacyLibraryMigration.migrate(box);
    }
    return box;
  }

  Stream<EpubReadingSummary?> watchReading() async* {
    // Home can load its first frame without waiting for the EPUB library.
    final box = await AppHive.openBox<dynamic>('epub_library_$accountId');
    yield _recentReading(box);
    await for (final _ in box.watch()) {
      yield _recentReading(box);
    }
  }

  EpubReadingSummary? _recentReading(Box<dynamic> box) {
    EpubReadingSummary? selected;
    var timestamp = '';
    for (final book in box.values.whereType<Map>()) {
      final id = book['id'];
      if (id is! String || epubStatus(book) != EpubReadingStatus.reading) {
        continue;
      }
      final at =
          (book['foliateHash'] == book['sha256']
              ? book['foliateTime']
              : null) ??
          book['positionChangedAt'];
      final candidateTime = (at ?? book['addedAt'])?.toString() ?? '';
      if (selected != null && candidateTime.compareTo(timestamp) <= 0) continue;
      timestamp = candidateTime;
      selected = (
        id: id,
        title: (book['title'] ?? book['name'] ?? 'EPUB').toString(),
        chapter:
            book['foliateHash'] != null && book['foliateHash'] == book['sha256']
            ? book['foliateChapter'] as String?
            : null,
        progress: epubProgress(book),
        savedAt: at is String ? DateTime.tryParse(at) : null,
      );
    }
    return selected;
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
        box.values.whereType<Map>().any((b) => b['storagePath'] == path)) {
      return;
    }
    try {
      await deleteEpubBinary(path);
    } catch (_) {
      /* Remoção física pendente. */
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
  }
}
