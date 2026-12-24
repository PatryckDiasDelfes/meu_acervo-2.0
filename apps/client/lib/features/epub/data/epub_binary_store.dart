import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import 'dart:typed_data';

import 'epub_binary_store_stub.dart'
    if (dart.library.io) 'epub_binary_store_io.dart'
    as platform;

/// Persiste o conteúdo EPUB fora do Hive quando há armazenamento de arquivos.
///
/// No Web, o fallback mantém os bytes no IndexedDB/Hive, pois o navegador não
/// oferece um caminho de arquivo persistente acessível ao aplicativo.
Future<String?> saveEpubBinary(String id, Uint8List bytes) =>
    platform.saveEpubBinary(id, bytes);

Future<Uint8List?> readEpubBinary(String path) => platform.readEpubBinary(path);

Future<void> deleteEpubBinary(String path) => platform.deleteEpubBinary(path);

Future<int?> epubBinaryLength(String path) => platform.epubBinaryLength(path);

Future<bool> isManagedEpubBinary(String path) =>
    platform.isManagedEpubBinary(path);

bool isEpubRecord(Map record) =>
    record['id'] is String &&
    (record['name'] is String ||
        record['title'] is String ||
        record['bytes'] is List ||
        record['storagePath'] is String ||
        record['pendingDeletePath'] is String);

Future<void> restoreEpubFile(
  Map<String, dynamic> record,
  Uint8List bytes, {
  required Future<void> Function(Map<String, dynamic>) commit,
  required Future<String?> Function(Uint8List) write,
  Future<void> Function(String) discard = deleteEpubBinary,
}) async {
  if (record['sha256'] != await compute(_digest, bytes)) {
    throw const FormatException(
      'Selecione o mesmo EPUB original. O conteúdo deste arquivo é diferente.',
    );
  }
  final path = await write(bytes);
  final updated = {...record}
    ..remove('bytes')
    ..remove('storagePath');
  if (path == null) {
    updated['bytes'] = bytes;
  } else {
    updated['storagePath'] = path;
  }
  try {
    await commit(updated);
  } catch (_) {
    if (path != null) await discard(path);
    rethrow;
  }
}

String _digest(Uint8List bytes) => sha256.convert(bytes).toString();
