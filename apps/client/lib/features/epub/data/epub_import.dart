import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:xml/xml.dart';

const epubImportLimit = 25 * 1024 * 1024;
const _unpackedLimit = 100 * 1024 * 1024;
const _coverLimit = 2 * 1024 * 1024;
const _xmlLimit = 1024 * 1024;
const _invalid = FormatException('O arquivo não contém um EPUB válido.');

bool _safePath(String path) =>
    path.isNotEmpty &&
    !path.startsWith('/') &&
    !path.contains(r'\') &&
    !path.contains(':') &&
    !path.contains('\u0000') &&
    !path.split('/').any((segment) => segment == '..' || segment == '.');

typedef EpubDetails = ({String hash, String? title, Uint8List? cover});

void validateEpub(Uint8List bytes) => _readPackage(bytes);

({String? title, Uint8List? cover}) _readPackage(Uint8List bytes) {
  if (bytes.length > epubImportLimit) {
    throw const FormatException('Selecione um EPUB de até 25 MiB.');
  }

  try {
    final directory = ZipDirectory()
      ..read(InputMemoryStream(bytes), verify: true);
    if (directory.fileHeaders.isEmpty || directory.fileHeaders.length > 10000) {
      throw _invalid;
    }

    final files = <String, ZipFile>{};
    var unpackedSize = 0;
    for (final header in directory.fileHeaders) {
      final file = header.file!;
      unpackedSize += file.uncompressedSize;
      if (!_safePath(file.filename) ||
          (header.externalFileAttributes >> 16) & 0xf000 == 0xa000 ||
          file.flags & 1 != 0 ||
          !const [
            CompressionType.none,
            CompressionType.deflate,
          ].contains(file.compressionMethod) ||
          file.uncompressedSize < 0 ||
          unpackedSize > _unpackedLimit ||
          files.containsKey(file.filename)) {
        throw _invalid;
      }
      files[file.filename] = file;
    }

    String readText(String path, int limit) {
      final file = files[path];
      if (file == null ||
          file.uncompressedSize == 0 ||
          file.uncompressedSize > limit) {
        throw _invalid;
      }
      file.verify = true;
      file.throwOnError = true;
      return utf8.decode(file.getStream().toUint8List());
    }

    if (readText('mimetype', 20) != 'application/epub+zip') throw _invalid;
    final container = XmlDocument.parse(
      readText('META-INF/container.xml', _xmlLimit),
    ).rootElement;
    if (container.localName != 'container') throw _invalid;
    final rootfiles = container.childElements
        .where((node) => node.localName == 'rootfiles')
        .expand((node) => node.childElements);
    for (final rootfile in rootfiles.where(
      (node) => node.localName == 'rootfile',
    )) {
      final path = rootfile.getAttribute('full-path');
      if (path == null || !_safePath(path) || !files.containsKey(path)) {
        continue;
      }
      final package = XmlDocument.parse(readText(path, _xmlLimit)).rootElement;
      if (package.localName != 'package') continue;
      final manifest = package.childElements
          .where((node) => node.localName == 'manifest')
          .expand((node) => node.childElements)
          .where((node) => node.localName == 'item');
      final items = {
        for (final item in manifest) item.getAttribute('id'): item,
      };
      final spine = package.childElements
          .where((node) => node.localName == 'spine')
          .expand((node) => node.childElements)
          .where((node) => node.localName == 'itemref');
      if (spine.isEmpty) continue;

      final base = Uri(path: '/$path');
      ZipFile? itemFile(XmlElement? item) {
        final href = item?.getAttribute('href');
        if (href == null || href.isEmpty) return null;
        final resolved = base.resolve(href);
        if (resolved.hasScheme || resolved.hasAuthority) return null;
        final entry = Uri.decodeComponent(resolved.path.substring(1));
        return _safePath(entry) ? files[entry] : null;
      }

      if (!spine.every(
        (node) => itemFile(items[node.getAttribute('idref')]) != null,
      )) {
        continue;
      }

      final metadata = package.childElements
          .where((node) => node.localName == 'metadata')
          .expand((node) => node.childElements);
      final title = metadata
          .where((node) => node.localName == 'title')
          .map((node) => node.innerText.trim())
          .where((text) => text.isNotEmpty)
          .firstOrNull;
      final legacyCover = metadata
          .where(
            (node) =>
                node.localName == 'meta' &&
                node.getAttribute('name') == 'cover',
          )
          .firstOrNull
          ?.getAttribute('content');
      final coverItem =
          manifest.where((item) {
            final properties = item.getAttribute('properties') ?? '';
            return properties.split(RegExp(r'\s+')).contains('cover-image');
          }).firstOrNull ??
          (legacyCover == null ? null : items[legacyCover]);

      Uint8List? cover;
      if (const {
        'image/jpeg',
        'image/png',
        'image/gif',
        'image/webp',
      }.contains(coverItem?.getAttribute('media-type'))) {
        try {
          final file = itemFile(coverItem);
          if (file != null &&
              file.uncompressedSize > 0 &&
              file.uncompressedSize <= _coverLimit) {
            file.verify = true;
            file.throwOnError = true;
            final raw = file.getStream().toUint8List();
            if (raw.length <= _coverLimit) cover = raw;
          }
        } catch (_) {
          // A malformed optional cover does not prevent reading the book.
        }
      }
      return (title: title, cover: cover);
    }
    throw _invalid;
  } catch (_) {
    throw _invalid;
  }
}

String inspectEpub(Uint8List bytes) {
  return inspectEpubBook(bytes).hash;
}

EpubDetails inspectEpubBook(Uint8List bytes) {
  final details = _readPackage(bytes);
  return (
    hash: sha256.convert(bytes).toString(),
    title: details.title,
    cover: details.cover,
  );
}

Map<String, dynamic>? findImportedEpub(
  Iterable<dynamic> books,
  Uint8List bytes,
  String hash,
) {
  for (final book in books.whereType<Map>()) {
    final savedHash = book['sha256'];
    final storedBytes = book['bytes'];
    if (savedHash == hash ||
        (savedHash == null &&
            storedBytes is List &&
            listEquals(storedBytes, bytes))) {
      return Map<String, dynamic>.from(book);
    }
  }
  return null;
}
