import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import '../data/backup.dart';
import '../data/guest_library.dart';
import '../data/sheet.dart';
import 'controllers/collector_controller.dart';

typedef GuestLibraryImportPreview = ({ImportPreview file, int duplicateIsbns});

/// Orquestra a prévia e a confirmação de importações do acervo local.
///
/// O parsing pesado é executado em isolate; a gravação continua sob controle
/// do repositório local e só ocorre depois da confirmação apresentada pela UI.
class GuestLibraryImportCoordinator {
  Future<GuestLibraryImportPreview> preview({
    required String filename,
    required Uint8List bytes,
    required CollectorController collector,
  }) async {
    final file = await compute(previewSheet, (filename.toLowerCase(), bytes));
    final duplicateIsbns = file.books
        .where((book) => collector.index.containsKey(barcode(book.isbn)))
        .length;
    return (file: file, duplicateIsbns: duplicateIsbns);
  }

  Future<int> import({
    required GuestLibrary library,
    required String collectionId,
    required List<GuestCopy> books,
    Map<String, Uint8List> covers = const {},
  }) {
    return library.importBooks(collectionId, books, covers: covers);
  }
}
