import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_controller.dart';

void main() {
  late Directory directory;
  late Box<dynamic> library;
  late EpubReaderAnnotationController controller;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'epub-reader-annotations-',
    );
    Hive.init(directory.path);
    library = await Hive.openBox<dynamic>('reader-annotations');
    await library.put('book-annotations', <String, dynamic>{
      'id': 'book-annotations',
      'annotations': [
        <String, dynamic>{
          'cfi': 'epubcfi(/6/4)',
          'text': 'Trecho destacado',
          'note': '',
          'type': 'highlight',
          'color': 0xFFFFE082,
          'createdAt': '2026-12-10T10:00:00.000',
        },
      ],
    });
    controller = EpubReaderAnnotationController(
      bookId: 'book-annotations',
      library: library,
      engine: EpubController(),
    );
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('lê anotações no formato legado sem alterar seus campos', () {
    final annotations = controller.readAnnotations();

    expect(annotations, hasLength(1));
    expect(annotations.single['cfi'], 'epubcfi(/6/4)');
    expect(annotations.single['text'], 'Trecho destacado');
    expect(annotations.single['color'], 0xFFFFE082);
  });

  test('atualiza somente a nota da anotação correspondente', () async {
    await controller.updateAnnotationNote(
      cfi: 'epubcfi(/6/4)',
      note: 'Revisar esta ideia.',
    );

    final stored = library.get('book-annotations') as Map;
    final annotations = stored['annotations'] as List;
    expect(annotations.single['note'], 'Revisar esta ideia.');
    expect(annotations.single['text'], 'Trecho destacado');
    expect(annotations.single['type'], 'highlight');
  });

  test('não grava nota quando o CFI não existe', () async {
    await controller.updateAnnotationNote(
      cfi: 'epubcfi(/6/999)',
      note: 'Nota órfã',
    );

    final stored = library.get('book-annotations') as Map;
    expect((stored['annotations'] as List).single['note'], '');
  });

  test('retorna listas vazias quando o livro não possui registros', () async {
    await library.put('book-annotations', <String, dynamic>{
      'id': 'book-annotations',
    });

    expect(controller.readAnnotations(), isEmpty);
    expect(controller.readBookmarks(), isEmpty);
  });

  test(
    'falha explicitamente se o livro foi removido antes da gravação',
    () async {
      await library.delete('book-annotations');

      await expectLater(
        controller.updateAnnotationNote(cfi: 'epubcfi(/6/4)', note: 'Nota'),
        throwsA(isA<StateError>()),
      );
    },
  );
}
