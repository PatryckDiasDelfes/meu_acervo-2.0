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

  test('lê título e capa nos formatos EPUB 2 e EPUB 3', () {
    for (final legacy in [true, false]) {
      final details = inspectEpubBook(
        zip({
          ...epubEntries,
          'OPS/book.opf':
              '<package xmlns:dc="http://purl.org/dc/elements/1.1/">'
              '<metadata><dc:title>Meu Livro</dc:title>'
              '${legacy ? '<meta name="cover" content="capa"/>' : ''}</metadata>'
              '<manifest><item id="one" href="chapter.xhtml"/>'
              '<item id="capa" href="images/a%20b.png" media-type="image/png"'
              '${legacy ? '' : ' properties="cover-image"'} />'
              '</manifest><spine><itemref idref="one"/></spine></package>',
          'OPS/images/a b.png': 'imagem',
        }),
      );
      expect(details.title, 'Meu Livro');
      expect(details.cover, 'imagem'.codeUnits);
    }
  });

  test('rejeita arquivos superiores ao limite de importação', () {
    final bytes = Uint8List(epubImportLimit + 1);
    expect(() => validateEpub(bytes), throwsFormatException);
  });

  test(
    'identifica o mesmo arquivo mesmo quando o nome muda e mantém a posição',
    () {
      final bytes = zip(epubEntries);
      final hash = inspectEpub(bytes);
      final old = {
        'name': 'Original.epub',
        'bytes': bytes,
        'cfi': 'posição salva',
      };
      final current = {...old, 'sha256': hash};
      final otherEdition = zip({
        ...epubEntries,
        'OPS/chapter.xhtml': '<html><body>Outra edição</body></html>',
      });

      expect(findImportedEpub([current], bytes, hash)?['cfi'], 'posição salva');
      expect(findImportedEpub([old], bytes, hash)?['name'], 'Original.epub');
      expect(
        findImportedEpub(
          [old, current],
          otherEdition,
          inspectEpub(otherEdition),
        ),
        isNull,
      );
    },
  );
}
