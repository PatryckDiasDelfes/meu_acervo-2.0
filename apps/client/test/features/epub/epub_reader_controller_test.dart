import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controller.dart';

void main() {
  late Directory directory;
  late Box<dynamic> library;
  late EpubReaderController controller;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'epub-reader-controller-',
    );
    Hive.init(directory.path);
    library = await Hive.openBox<dynamic>('reader-controller');
    SharedPreferences.setMockInitialValues({});
    controller = EpubReaderController(
      book: {'id': 'book-controller'},
      library: library,
    );
  });

  tearDown(() async {
    await controller.dispose();
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test(
    'carrega preferências padrão quando não há configuração salva',
    () async {
      final preferences = await controller.loadPreferences();

      expect(preferences.fontSize, const EpubReaderPreferences().fontSize);
      expect(preferences.theme, EpubReaderTheme.light);
    },
  );

  test('persiste preferências específicas do livro', () async {
    final updated = const EpubReaderPreferences().copyWith(
      fontSize: 26,
      theme: EpubReaderTheme.sepia,
      lineHeight: 1.9,
    );

    await controller.persistPreferences(updated);
    final restored = await controller.loadPreferences();

    expect(restored.fontSize, 26);
    expect(restored.theme, EpubReaderTheme.sepia);
    expect(restored.lineHeight, 1.9);
  });

  test('persiste a posição sem apagar metadados do livro', () async {
    await library.put('book-controller', {
      'id': 'book-controller',
      'title': 'Livro com metadados',
      'annotations': [
        {'cfi': 'annotation-cfi', 'text': 'Trecho salvo'},
      ],
      'locations': 'cached-locations',
    });

    await controller.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/4)',
        endCfi: 'epubcfi(/6/6)',
        progress: 0.42,
      ),
    );
    await controller.flushPosition();

    final saved = library.get('book-controller') as Map;
    expect(saved['cfi'], 'epubcfi(/6/4)');
    expect(saved['progress'], 0.42);
    expect(saved['title'], 'Livro com metadados');
    expect(saved['locations'], 'cached-locations');
    expect(saved['annotations'], hasLength(1));
    expect(saved['positionChangedAt'], isA<String>());
  });

  test('ignora posição com progresso inválido', () async {
    await library.put('book-controller', {'id': 'book-controller'});

    await controller.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/4)',
        endCfi: 'epubcfi(/6/6)',
        progress: double.nan,
      ),
    );
    await controller.flushPosition();

    final saved = library.get('book-controller') as Map;
    expect(saved.containsKey('cfi'), isFalse);
  });

  test('salva, renomeia e remove perfis de leitura', () async {
    final appearance = const EpubReaderPreferences().copyWith(
      fontSize: 22,
      theme: EpubReaderTheme.green,
    );

    await controller.saveProfile('Confortável', appearance);
    expect(controller.readProfiles().keys, contains('Confortável'));

    await controller.renameProfile('Confortável', 'Leitura noturna');
    expect(controller.readProfiles().keys, contains('Leitura noturna'));
    expect(controller.readProfiles().keys, isNot(contains('Confortável')));

    await controller.deleteProfile('Leitura noturna');
    expect(controller.readProfiles(), isEmpty);
  });

  test('não permite duplicar nomes de perfis', () async {
    await controller.saveProfile('Padrão', const EpubReaderPreferences());

    await expectLater(
      controller.saveProfile(' padrão ', const EpubReaderPreferences()),
      throwsA(isA<StateError>()),
    );
  });

  test('salva e recupera padrão de aparência da conta', () async {
    final appearance = const EpubReaderPreferences().copyWith(
      fontSize: 24,
      theme: EpubReaderTheme.amoled,
    );

    await controller.saveAccountDefaults(appearance);
    final restored = controller.loadAccountDefaults();

    expect(restored, isNotNull);
    expect(restored!.fontSize, 24);
    expect(restored.theme, EpubReaderTheme.amoled);
  });
}
