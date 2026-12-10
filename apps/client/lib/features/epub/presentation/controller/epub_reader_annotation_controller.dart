import 'package:flutter/material.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';

/// Persiste e restaura anotações, destaques, sublinhados e marcadores do livro.
///
/// O formato gravado no Hive é mantido compatível com as versões anteriores.
class EpubReaderAnnotationController {
  EpubReaderAnnotationController({
    required this.bookId,
    required this.library,
    required this.engine,
  });

  final String bookId;
  final Box<dynamic> library;
  final EpubController engine;

  Map<String, dynamic>? get _book {
    final value = library.get(bookId);
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  List<Map<String, dynamic>> _readEntries(String key) {
    final current = _book;
    if (current == null) return <Map<String, dynamic>>[];
    final raw = current[key];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  Future<void> _writeEntries(
    String key,
    List<Map<String, dynamic>> entries,
  ) async {
    final current = _book;
    if (current == null) {
      throw StateError('O livro não está mais disponível na biblioteca.');
    }
    await library.put(bookId, {...current, key: entries});
  }

  List<Map<String, dynamic>> readBookmarks() => _readEntries('bookmarks');

  List<Map<String, dynamic>> readAnnotations() => _readEntries('annotations');

  Future<bool> addBookmark(EpubLocation location) async {
    final bookmarks = readBookmarks();
    if (bookmarks.any((entry) => entry['cfi'] == location.startCfi)) {
      return false;
    }
    bookmarks.add({
      'cfi': location.startCfi,
      'progress': location.progress,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _writeEntries('bookmarks', bookmarks);
    return true;
  }

  Future<void> deleteBookmark(String cfi) async {
    final bookmarks = readBookmarks()
      ..removeWhere((entry) => entry['cfi'] == cfi);
    await _writeEntries('bookmarks', bookmarks);
  }

  Future<void> saveAnnotation({
    required String cfi,
    required String text,
    required bool underline,
    int color = 0xFFFFE082,
  }) async {
    final annotations = readAnnotations()
      ..removeWhere((entry) => entry['cfi'] == cfi);
    annotations.add({
      'cfi': cfi,
      'text': text,
      'note': '',
      'type': underline ? 'underline' : 'highlight',
      'color': color,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _writeEntries('annotations', annotations);
    if (underline) {
      engine.addUnderline(cfi: cfi);
    } else {
      engine.addHighlight(cfi: cfi, color: Color(color));
    }
  }

  Future<void> updateAnnotationNote({
    required String cfi,
    required String note,
  }) async {
    if (_book == null) {
      throw StateError('O livro não está mais disponível na biblioteca.');
    }
    final annotations = readAnnotations();
    var found = false;
    for (final annotation in annotations) {
      if (annotation['cfi'] == cfi) {
        annotation['note'] = note;
        found = true;
      }
    }
    if (found) await _writeEntries('annotations', annotations);
  }

  Future<void> deleteAnnotation(
    String cfi, {
    required bool underline,
  }) async {
    final annotations = readAnnotations()
      ..removeWhere((entry) => entry['cfi'] == cfi);
    await _writeEntries('annotations', annotations);
    if (underline) {
      engine.removeUnderline(cfi: cfi);
    } else {
      engine.removeHighlight(cfi: cfi);
    }
  }

  Future<void> restoreAnnotations() async {
    for (final annotation in readAnnotations()) {
      final cfi = annotation['cfi'];
      if (cfi is! String || cfi.isEmpty) continue;
      if (annotation['type'] == 'underline') {
        engine.addUnderline(cfi: cfi);
      } else {
        final color = (annotation['color'] as num?)?.toInt() ?? 0xFFFFE082;
        engine.addHighlight(cfi: cfi, color: Color(color));
      }
    }
  }
}
