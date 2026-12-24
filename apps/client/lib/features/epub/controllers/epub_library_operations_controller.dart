import '../data/epub_open.dart' show bookBytes, epubHash;
import '../domain/epub_library_catalog.dart';

import 'package:file_saver/file_saver.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import '../data/epub_binary_store.dart';
import '../data/epub_import.dart';
import '../data/epub_import_queue.dart';
import '../data/epub_library_repository.dart';

typedef EpubImportResult = ({
  int imported,
  int duplicates,
  List<String> failures,
});

class EpubLibraryOperationsController {
  const EpubLibraryOperationsController(this._repository);
  final EpubLibraryRepository _repository;

  List<Map<String, dynamic>> books(Box<dynamic> library) => orderEpubBooks(
    library.values
        .whereType<Map>()
        .where(isEpubRecord)
        .map(Map<String, dynamic>.from),
  );

  Future<void> migrateLegacy(
    Box<dynamic> box, {
    required bool Function() active,
    required bool Function() busy,
    required VoidCallback changed,
  }) async {
    for (final key in box.keys.toList()) {
      while (active() && busy()) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!active() || !box.isOpen) return;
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
      if (!active() || !box.isOpen) return;
      try {
        if (!await _repository.patch(key, book, {
          'title': ?details?.title,
          'cover': ?details?.cover,
          'sha256': ?details?.hash,
          'metadataLoaded': true,
        })) {
          continue;
        }
      } catch (_) {
        continue;
      }
      if (active()) changed();
      // Entrega tempo de CPU e I/O à navegação/leitura entre registros legados.
      await Future<void>.delayed(const Duration(milliseconds: 35));
    }
  }

  Future<EpubImportResult> importBatch(
    List<XFile> files, {
    required bool Function() cancelled,
    required void Function(int, int, String) preparing,
    required Future<EpubImportResult> Function(Object) process,
  }) async {
    if (files.length > EpubImportQueue.maxBatchSize) {
      return (
        imported: 0,
        duplicates: 0,
        failures: [
          'Selecione até ${EpubImportQueue.maxBatchSize} EPUBs por importação.',
        ],
      );
    }
    _repository.beginImport();
    try {
      final failures = <String>[];
      var imported = 0;
      var duplicates = 0;

      for (var index = 0; index < files.length; index++) {
        if (cancelled()) break;
        preparing(index, files.length, files[index].name);

        final staged = await _repository.stage(files[index]);
        if (staged.error != null) {
          failures.add(staged.error!);
          continue;
        }
        final key = staged.id;
        if (key == null) continue;

        if (cancelled()) break;
        final result = await process(key);
        imported += result.imported;
        duplicates += result.duplicates;
        failures.addAll(result.failures);
      }

      return (imported: imported, duplicates: duplicates, failures: failures);
    } finally {
      _repository.endImport();
    }
  }

  Future<bool> restore(
    Map<String, dynamic> book,
    XFile file, {
    required bool Function() active,
  }) async {
    if (!active()) return false;
    final id = book['id'] as String;
    _repository.beginRestore(id);
    try {
      if (await file.length() > epubImportLimit) {
        throw const FormatException('EPUB acima do limite de importação.');
      }
      final data = await file.readAsBytes();
      if (data.length > epubImportLimit) {
        throw const FormatException('EPUB acima do limite de importação.');
      }
      if (!active()) return false;
      await _repository.restore(book, data);
      return true;
    } finally {
      _repository.endRestore(id);
    }
  }

  Future<void> export(Map<String, dynamic> book) async {
    final id = book['id'] as String;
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
}
