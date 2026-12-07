import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/data/epub_import.dart';

Uint8List zip(Map<String, String> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.addFile(ArchiveFile.string(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

const epubEntries = {
  'mimetype': 'application/epub+zip',
  'META-INF/container.xml':
      '<container><rootfiles><rootfile full-path="OPS/book.opf"/>'
      '</rootfiles></container>',
  'OPS/book.opf':
      '<package><manifest><item id="one" href="chapter.xhtml"/></manifest>'
      '<spine><itemref idref="one"/></spine></package>',
  'OPS/chapter.xhtml': '<html><body>Capítulo</body></html>',
};

void main() {
  test('aceita um EPUB com contêiner e pacote', () {
    expect(() => validateEpub(zip(epubEntries)), returnsNormally);
  });

  test(
    'rejeita ZIP comum, pacote ausente, XML inválido e caminhos inseguros',
    () {
      for (final entries in [
        {'readme.txt': 'ZIP comum'},
        {...epubEntries}..remove('OPS/book.opf'),
        {...epubEntries}..remove('OPS/chapter.xhtml'),
        {...epubEntries, 'OPS/book.opf': '<xml-aberto>'},
        {...epubEntries, '../fora.txt': 'inválido'},
      ]) {
        expect(() => validateEpub(zip(entries)), throwsFormatException);
      }
    },
  );

  test('rejeita arquivos superiores ao limite de importação', () {
    final bytes = Uint8List(epubImportLimit + 1);
    expect(() => validateEpub(bytes), throwsFormatException);
  });
}
