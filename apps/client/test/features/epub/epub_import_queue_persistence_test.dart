import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/epub/data/epub_import.dart';

Uint8List _epubBytes(String title) {
  final archive = Archive()
    ..addFile(ArchiveFile.string('mimetype', 'application/epub+zip'))
    ..addFile(
      ArchiveFile.string(
        'META-INF/container.xml',
        '<container><rootfiles><rootfile full-path="OPS/book.opf"/>'
            '</rootfiles></container>',
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'OPS/book.opf',
        '<package><metadata><title>$title</title></metadata>'
            '<manifest><item id="chapter" href="chapter.xhtml"/>'
            '</manifest><spine><itemref idref="chapter"/></spine></package>',
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'OPS/chapter.xhtml',
        '<html><body>$title</body></html>',
      ),
    );
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-queue-test-');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('persiste 40 EPUBs preparados e identifica 20 duplicatas', () async {
    final queue = await Hive.openBox<dynamic>('epub_import_queue_stress');
    final imported = <Map<String, dynamic>>[];
    // ZIP timestamps can change between encodes. Duplicate the actual files.
    final originals = List.generate(20, (index) => _epubBytes('Livro $index'));
    var duplicates = 0;

    for (var index = 0; index < 40; index++) {
      final title = index < 20 ? 'Livro $index' : 'Livro ${index - 20}';
      final bytes = Uint8List.fromList(originals[index % 20]);
      final details = inspectEpubBook(bytes);
      await queue.put('item-$index', {
        'id': 'item-$index',
        'name': '$title.epub',
        'bytes': bytes,
        'sha256': details.hash,
        'queuedAt': DateTime.now().toIso8601String(),
      });

      if (findImportedEpub(imported, bytes, details.hash) != null) {
        duplicates++;
      } else {
        imported.add({
          'id': 'book-$index',
          'bytes': bytes,
          'sha256': details.hash,
        });
      }
    }

    expect(queue, hasLength(40));
    expect(imported, hasLength(20));
    expect(duplicates, 20);

    await queue.close();
    final restored = await Hive.openBox<dynamic>('epub_import_queue_stress');
    expect(restored, hasLength(40));
    expect(
      restored.values.whereType<Map>().every(
        (item) =>
            item['bytes'] is Uint8List &&
            (item['sha256'] as String?)?.isNotEmpty == true,
      ),
      isTrue,
    );
  });
}
