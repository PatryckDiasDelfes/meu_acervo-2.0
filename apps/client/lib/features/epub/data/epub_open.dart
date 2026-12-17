import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:hive_ce/hive.dart';

import 'range_source.dart';
import 'epub_binary_store.dart';

class OpenedEpub {
  OpenedEpub._(this.book, this.hash, this._source);
  final Map<String, dynamic> book;
  final String hash;
  RangeSource? _source;
  RangeSource? get source => _source;
  Future<void> close() async {
    final current = _source;
    _source = null;
    await current?.close();
  }

  Future<void> prepareFallback() async {
    if (_source == null) return;
    await close();
    book['bytes'] = await _verifiedBytes(book['storagePath'] as String, hash);
  }

  static const missing =
      'Arquivo ausente ou alterado. No menu do livro, escolha Restaurar EPUB original.';
  static Future<Uint8List> _verifiedBytes(String path, String hash) async {
    final bytes = await readEpubBinary(path);
    if (bytes == null ||
        (hash.isNotEmpty && await compute(epubHash, bytes) != hash)) {
      throw const FormatException(missing);
    }
    return bytes;
  }

  static Future<OpenedEpub?> prepare(
    Box<dynamic> box,
    String id, {
    required bool stream,
  }) async {
    final saved = box.get(id);
    if (saved is! Map) return null;
    final book = Map<String, dynamic>.from(saved);
    final path = book['storagePath'];
    var hash = (book['sha256'] as String?)?.trim() ?? '';
    if (book['bytes'] is! List && path is String) {
      if (stream && hash.isNotEmpty) {
        try {
          final source = await openVerified(path, hash);
          if (source != null) return OpenedEpub._(book, hash, source);
        } catch (_) {
          throw const FormatException(missing);
        }
      }
      book['bytes'] = await _verifiedBytes(path, hash);
    }
    if (book['bytes'] is! List) {
      throw const FormatException(
        'Este registro não contém um arquivo EPUB recuperável.',
      );
    }
    if (hash.isEmpty) {
      hash = await compute(epubHash, bookBytes(book['bytes']));
      book['sha256'] = hash;
      final latest = box.get(id);
      if (latest is! Map ||
          latest['storagePath'] != path ||
          latest['sha256'] != saved['sha256']) {
        return null;
      }
      try {
        await box.put(id, {...latest, 'sha256': hash});
      } catch (_) {
        // Reading can continue without persisting the legacy hash.
      }
    }
    return OpenedEpub._(book, hash, null);
  }
}

Uint8List bookBytes(List bytes) =>
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

String epubHash(Uint8List bytes) => sha256.convert(bytes).toString();
