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
